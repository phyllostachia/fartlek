import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

const minimumWorkoutMinutes = 30;

bool qualifiesForHistory(int seconds) =>
    seconds >= const Duration(minutes: minimumWorkoutMinutes).inSeconds;

typedef Block = ({int run, int walk});
typedef Session = ({
  int minutes,
  int seconds,
  int level,
  int? effort,
  int date,
  int? average,
  int? peak,
});

typedef HeartReading = ({int ms, int bpm, int segment});
typedef SessionDetail = ({int? run, List<HeartReading> samples});

class Journal {
  Journal(this.db);
  final SharedPreferences db;
  final history = <Session>[];
  static const key = 'sessions.v1';
  void load() {
    history.clear();
    for (final line in db.getStringList(key) ?? <String>[]) {
      try {
        final v = jsonDecode(line) as List;
        if (!qualifiesForHistory(v[1] as int)) continue;
        history.add((
          minutes: v[0] as int,
          seconds: v[1] as int,
          level: v[2] as int,
          effort: v[3] as int?,
          date: v[4] as int,
          average: v.length > 5 ? v[5] as int? : null,
          peak: v.length > 6 ? v[6] as int? : null,
        ));
      } catch (_) {
        continue;
      }
    }
  }

  // Keep the large series separate so browsing summaries never decodes it.
  String _detailKey(int date) => 'workout.detail.$date';
  SessionDetail details(Session entry) {
    final raw = db.getString(_detailKey(entry.date));
    if (raw != null) {
      try {
        final values = jsonDecode(raw) as List;
        final run = values.first as int?;
        return (
          run: run != null && run >= 0 && run <= entry.seconds ? run : null,
          samples: [
            for (int i = 1; i < values.length; i += 3)
              (
                ms: values[i] as int,
                bpm: values[i + 1] as int,
                segment: values[i + 2] as int,
              ),
          ],
        );
      } catch (_) {
        /* The summary is still usable if the series is corrupt. */
      }
    }
    return (run: null, samples: <HeartReading>[]);
  }

  Future<bool> save(
    Session entry, {
    int? runSeconds,
    List<HeartReading> samples = const [],
  }) async {
    if (!qualifiesForHistory(entry.seconds)) return true;
    final rows = [...history, entry];
    if (runSeconds != null || samples.isNotEmpty) {
      final saved = await db.setString(
        _detailKey(entry.date),
        jsonEncode([
          runSeconds,
          for (final point in samples) ...[point.ms, point.bpm, point.segment],
        ]),
      );
      if (!saved) return false;
    }
    final saved = await db.setStringList(key, [
      for (final s in rows)
        jsonEncode([
          s.minutes,
          s.seconds,
          s.level,
          s.effort,
          s.date,
          s.average,
          s.peak,
        ]),
    ]);
    if (saved) history.add(entry);
    return saved;
  }
}

// Effort: 0 easy, 1 comfortable, 2 hard. Require two easy sessions
// at the same level before increasing the running fraction.
int nextLevel(List<Session> history, int minutes) {
  // Short trials can be reviewed without changing the next workout.
  history = history.where((s) => qualifiesForHistory(s.seconds)).toList();
  if (history.isEmpty) return 0;
  final last = history.last;
  bool easy(Session s) =>
      s.effort == 0 &&
      s.seconds == s.minutes * 60 &&
      s.level == last.level &&
      s.minutes >= minutes;
  var level = last.level;
  if (last.effort == 2 || last.seconds < last.minutes * 54) {
    level--;
  } else if (history.length >= 2 && history.reversed.take(2).every(easy)) {
    level++;
  }
  return level.clamp(-4, 4);
}

List<Block> plan(int minutes, int level) {
  // Five minutes walking at each end. Longer outings start with
  // a smaller running fraction. Distribute spare seconds evenly.
  final middle = (minutes - 10) * 60;
  final count = (middle / 300).round();
  final share = (.60 + .05 * level - (minutes - 30) / 200).clamp(.25, .8);
  return [
    (run: 0, walk: 300),
    for (var i = 0; i < count; i++)
      cycle(middle ~/ count + (i < middle % count ? 1 : 0), share),
    (run: 0, walk: 300),
  ];
}

Block cycle(int seconds, double share) {
  final run = (seconds * share / 5).round() * 5;
  return (run: run, walk: seconds - run);
}

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'training.dart';

class WorkoutStore {
  WorkoutStore(this._db) {
    _load();
  }
  final SharedPreferences _db;
  int get minutes => _db.getInt('minutes') ?? minimumWorkoutMinutes;
  Future<bool> setMinutes(int value) => _db.setInt('minutes', value);
  final _history = <Session>[];
  List<Session> get history => List.unmodifiable(_history);
  static const key = 'session';
  void _load() {
    for (final line in _db.getStringList(key) ?? <String>[]) {
      try {
        final v = jsonDecode(line) as List;
        if (v.length != 7 || !qualifiesForHistory(v[1] as int)) continue;
        _history.add((
          minutes: v[0] as int,
          seconds: v[1] as int,
          level: v[2] as int,
          effort: v[3] as int?,
          date: v[4] as int,
          average: v[5] as int?,
          peak: v[6] as int?,
        ));
      } catch (_) {
        continue;
      }
    }
  }

  // Keep the large series separate so browsing summaries never decodes it.
  String _detailKey(int date) => 'workout.detail.$date';
  SessionDetail details(Session entry) {
    final raw = _db.getString(_detailKey(entry.date));
    if (raw == null) throw const FormatException('Missing detail');
    final values = jsonDecode(raw);
    if (values is! List || values.length % 3 != 1) {
      throw const FormatException('Invalid detail');
    }
    final run = values.first;
    if (run is! int || run < 0 || run > entry.seconds) {
      throw const FormatException('Invalid run duration');
    }
    return (
      run: run,
      samples: [
        for (int i = 1; i < values.length; i += 3)
          (
            ms: values[i] as int,
            bpm: values[i + 1] as int,
            segment: values[i + 2] as int,
          ),
      ],
    );
  }

  Future<void> save(Session entry, SessionDetail detail) async {
    if (!qualifiesForHistory(entry.seconds)) return;
    final rows = [..._history, entry];
    final detailSaved = await _db.setString(
      _detailKey(entry.date),
      jsonEncode([
        detail.run,
        for (final point in detail.samples) ...[
          point.ms,
          point.bpm,
          point.segment,
        ],
      ]),
    );
    if (!detailSaved) throw StateError('Failed to save detail');
    final saved = await _db.setStringList(key, [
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
    if (!saved) throw StateError('Failed to save session');
    _history.add(entry);
  }
}

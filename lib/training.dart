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
typedef SessionDetail = ({int run, List<HeartReading> samples});

// Effort: 0 easy, 1 comfortable, 2 hard. Require two easy sessions
// at the same level before increasing the running fraction.
int nextLevel(List<Session> history, int minutes) {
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

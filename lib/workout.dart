import 'dart:async';

import 'package:flutter/foundation.dart';

import 'heart.dart';
import 'store.dart';
import 'training.dart';

class WorkoutController extends ChangeNotifier {
  WorkoutController(this.store, this.onFinished)
    : _totalMinutes = store.minutes.clamp(minMinutes, maxMinutes) {
    _refresh();
  }
  final WorkoutStore store;
  final VoidCallback onFinished;
  static const minMinutes = minimumWorkoutMinutes, maxMinutes = 60;
  int _totalMinutes;
  int get totalMinutes => _totalMinutes;
  late List<Block> blocks;
  late int level;
  void _refresh() {
    level = nextLevel(store.history, totalMinutes);
    blocks = plan(totalMinutes, level);
  }

  void setTotalMinutes(double value) {
    if (started) return;
    final n = value.round().clamp(minMinutes, maxMinutes);
    if (n == totalMinutes) return;
    _totalMinutes = n;
    _refresh();
    store.setMinutes(n);
    notifyListeners();
  }

  late final heart = HeartMonitor(
    () => running,
    () => watch.elapsedMilliseconds,
  );
  final watch = Stopwatch();
  Timer? timer;
  int elapsed = 0, skipped = 0, runSeconds = 0;
  bool finishing = false;
  bool get running => watch.isRunning;
  bool get started =>
      running || watch.elapsedTicks > 0 || position > 0 || finishing;
  int get position => elapsed + skipped;
  int get duration => totalMinutes * 60;
  int get index {
    var t = position;
    for (var i = 0; i < blocks.length; i++) {
      t -= blocks[i].run + blocks[i].walk;
      if (t < 0) return i;
    }
    return blocks.length - 1;
  }

  Block get block => blocks[index];
  int get within =>
      position - blocks.take(index).fold<int>(0, (a, b) => a + b.run + b.walk);
  bool get jogging => within < block.run;
  int get remaining => block.run + (jogging ? 0 : block.walk) - within;
  void toggle() {
    if (finishing) return;
    if (running) {
      pause();
      tick();
    } else {
      watch.start();
      timer = Timer.periodic(const Duration(milliseconds: 250), (_) => tick());
    }
    notifyListeners();
  }

  void tick() {
    final now = watch.elapsed.inSeconds.clamp(0, duration - skipped);
    if (now == elapsed) return;
    // Count only the intersection with run phases, even after a delayed tick.
    var start = 0;
    for (final b in blocks) {
      runSeconds +=
          (now + skipped - start).clamp(0, b.run) -
          (position - start).clamp(0, b.run);
      start += b.run + b.walk;
    }
    elapsed = now;
    if (position >= duration) {
      finish();
    }
    notifyListeners();
  }

  void pause() {
    timer?.cancel();
    watch.stop();
  }

  void skip() {
    tick();
    if (finishing) return;
    skipped += remaining;
    if (position >= duration) finish();
    notifyListeners();
  }

  void finish() {
    if (finishing) return;
    finishing = true;
    pause();
    tick();
    notifyListeners();
    onFinished();
  }

  Future<void> complete(DateTime ended, int? effort) async {
    try {
      await store.save(
        (
          minutes: totalMinutes,
          seconds: elapsed,
          level: level,
          effort: effort,
          date: ended.millisecondsSinceEpoch,
          average: heart.average,
          peak: heart.peak,
        ),
        (run: runSeconds, samples: List.of(heart.session)),
      );
    } finally {
      if (!_disposed) {
        heart.resetStats();
        watch.reset();
        elapsed = skipped = runSeconds = 0;
        finishing = false;
        _refresh();

        notifyListeners();
      }
    }
  }

  bool _disposed = false;
  @override
  void dispose() {
    _disposed = true;
    pause();
    heart.dispose();
    super.dispose();
  }
}

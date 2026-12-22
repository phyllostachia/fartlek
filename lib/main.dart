import 'heart.dart';

import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import 'training.dart';

import 'package:material_ui/material_ui.dart';

part 'summary.dart';
part 'history.dart';

String clock(int seconds) =>
    "${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}";

class WorkoutSettingsModel extends ChangeNotifier {
  WorkoutSettingsModel({int totalMinutes = minMinutes, this.journal})
    : _totalMinutes = totalMinutes.clamp(minMinutes, maxMinutes) {
    refresh();
  }
  final Journal? journal;
  static const minMinutes = minimumWorkoutMinutes, maxMinutes = 60;
  int _totalMinutes;
  int get totalMinutes => _totalMinutes;
  late List<Block> blocks;
  late int level;
  void refresh() {
    level = nextLevel(journal?.history ?? [], totalMinutes);
    blocks = plan(totalMinutes, level);
  }

  void setTotalMinutes(double value) {
    if (started) return;
    final n = value.round().clamp(minMinutes, maxMinutes);
    if (n == totalMinutes) return;
    _totalMinutes = n;
    refresh();
    journal?.db.setInt('minutes', n);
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
  void toggle(BuildContext context) {
    if (running) {
      pause();
      tick(context);
    } else {
      watch.start();
      timer = Timer.periodic(
        const Duration(milliseconds: 250),
        (_) => tick(context),
      );
    }
    notifyListeners();
  }

  void tick(BuildContext context) {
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
      finish(context);
    }
    notifyListeners();
  }

  void pause() {
    timer?.cancel();
    watch.stop();
  }

  void skip(BuildContext context) {
    tick(context);
    if (finishing) return;
    skipped += remaining;
    if (position >= duration) finish(context);
    notifyListeners();
  }

  Future<void> finish(BuildContext context) async {
    if (finishing) return;
    finishing = true;
    pause();
    tick(context);
    notifyListeners();
    final ended = DateTime.now();
    final effort = await Navigator.of(context).push<int>(
      MaterialPageRoute(
        builder: (_) => _SummaryPage(
          seconds: elapsed,
          run: runSeconds,
          goal: duration,
          ended: ended,
          samples: List.of(heart.session),
          average: heart.average,
          peak: heart.peak,
        ),
      ),
    );
    if (qualifiesForHistory(elapsed)) {
      try {
        final ok = await journal?.save(
          (
            minutes: totalMinutes,
            seconds: elapsed,
            level: level,
            effort: effort,
            date: ended.millisecondsSinceEpoch,
            average: heart.average,
            peak: heart.peak,
          ),
          runSeconds: runSeconds,
          samples: heart.session,
        );
        if (ok == false) throw StateError('save');
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('训练记录保存失败')));
        }
      }
    }
    heart.resetStats();
    watch.reset();
    elapsed = skipped = runSeconds = 0;
    finishing = false;
    refresh();
    if (context.mounted) notifyListeners();
  }

  @override
  void dispose() {
    pause();
    heart.dispose();
    super.dispose();
  }
}

const _background = Color(0xFFFFF8F3);
const _ink = Color(0xFF3C332D);
const _muted = Color(0xFF84786E);
const _peach = Color(0xFFFFD9C2);
const _peachStrong = Color(0xFFA6532A);
const _track = Color(0xFFF0D0BA);
const _greenStrong = Color(0xFF668259);
const _greenTrack = Color(0xFFEAF1E5);
const _green = Color(0xFFB6CCA5);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final db = await SharedPreferences.getInstance();
  runApp(FartlekApp(journal: Journal(db)..load()));
}

class SettingsViewModel {
  final WorkoutSettingsModel model;

  SettingsViewModel(this.model);

  double get totalMinutes => model.totalMinutes.toDouble();
  void updateTotalMinutes(double value) => model.setTotalMinutes(value);
}

class FartlekApp extends StatefulWidget {
  final Journal? journal;
  const FartlekApp({super.key, this.journal});

  @override
  State<FartlekApp> createState() => _FartlekAppState();
}

class _FartlekAppState extends State<FartlekApp> {
  late final settings = WorkoutSettingsModel(
    journal: widget.journal,
    totalMinutes: widget.journal?.db.getInt('minutes') ?? minimumWorkoutMinutes,
  );
  @override
  void dispose() {
    settings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: _background,
        fontFamily: 'Arial',
        colorScheme: ColorScheme.fromSeed(seedColor: _peachStrong),
      ),
      home: WorkoutScreen(model: settings),
    );
  }
}

class WorkoutScreen extends StatelessWidget {
  final WorkoutSettingsModel model;

  const WorkoutScreen({super.key, required this.model});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListenableBuilder(
        listenable: model,
        builder: (context, _) => SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 760;
              return SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? 20 : 48,
                  vertical: compact ? 24 : 28,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1084),
                    child: _WorkoutMotion(
                      running: model.running,
                      child: Column(
                        children: [
                          _Header(model: model),
                          const SizedBox(height: 38),
                          compact
                              ? Column(
                                  children: [
                                    _TimerCard(model),
                                    SizedBox(height: 20),
                                    _HeartRateCard(model.heart),
                                  ],
                                )
                              : Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(flex: 2, child: _TimerCard(model)),
                                    SizedBox(width: 20),
                                    Expanded(
                                      child: _HeartRateCard(model.heart),
                                    ),
                                  ],
                                ),
                          const SizedBox(height: 24),
                          _IntervalProgress(model),
                          const SizedBox(height: 24),
                          _Controls(model),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final WorkoutSettingsModel model;

  const _Header({required this.model});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: model,
      builder: (context, _) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: '设置',
                onPressed: model.started
                    ? null
                    : () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => SettingsScreen(model: model),
                        ),
                      ),
                icon: const Icon(Icons.tune_rounded, color: _ink, size: 24),
                style: IconButton.styleFrom(
                  backgroundColor: const Color(0xFFFFEBDD),
                  padding: const EdgeInsets.all(12),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: '历史记录',
                onPressed: model.started
                    ? null
                    : () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => _HistoryPage(model.journal),
                        ),
                      ),
                icon: const Icon(Icons.history_rounded, color: _ink),
                style: IconButton.styleFrom(
                  backgroundColor: const Color(0xFFFFEBDD),
                  padding: const EdgeInsets.all(12),
                ),
              ),
            ],
          ),
          const SizedBox(width: 8),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  const Text(
                    '总用时',
                    style: TextStyle(color: _muted, fontSize: 13),
                  ),
                  const SizedBox(width: 24),
                  Text(
                    clock(model.elapsed),
                    style: TextStyle(color: _ink, fontSize: 27),
                  ),
                  const SizedBox(width: 18),
                  Text(
                    '/ ${model.totalMinutes.toString().padLeft(2, '0')}:00',
                    style: const TextStyle(color: _muted, fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// One reversible timeline for the control, the interval wave and the card.
class _WorkoutMotion extends StatefulWidget {
  const _WorkoutMotion({required this.running, required this.child});
  final bool running;
  final Widget child;
  @override
  State<_WorkoutMotion> createState() => _WorkoutMotionState();
}

class _WorkoutMotionState extends State<_WorkoutMotion>
    with SingleTickerProviderStateMixin {
  late final controller = AnimationController(
    vsync: this,
    value: widget.running ? 1 : 0,
    duration: const Duration(milliseconds: 1140),
    reverseDuration: const Duration(milliseconds: 810),
  );
  @override
  void didUpdateWidget(_WorkoutMotion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.running != oldWidget.running) {
      if (MediaQuery.disableAnimationsOf(context)) {
        controller.value = widget.running ? 1 : 0;
      } else if (widget.running) {
        controller.forward();
      } else {
        controller.reverse();
      }
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _Timeline(animation: controller.view, child: widget.child);
}

class _Timeline extends InheritedWidget {
  const _Timeline({required this.animation, required super.child});
  final Animation<double> animation;
  @override
  bool updateShouldNotify(_Timeline oldWidget) =>
      oldWidget.animation != animation;
  static Animation<double> of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Timeline>()!.animation;
}

class _Beat extends StatelessWidget {
  const _Beat({required this.child, required this.transform});
  final Widget child;
  final Widget Function(double, Widget) transform;
  @override
  Widget build(BuildContext context) {
    final animation = _Timeline.of(context);
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (_, child) => transform(animation.value, child!),
    );
  }
}

// Signed displacement. Each extremum has zero velocity so the same
// timeline can play backwards without snapping between poses.
double _spring(double t, {double preload = .32}) {
  if (t <= 0 || t >= 1) return 0;
  double arc(double start, double end, double from, double to) {
    final u = (t - start) / (end - start);
    return from + (to - from) * u * u * (3 - 2 * u);
  }

  if (t < .14) return arc(0, .14, 0, -preload);
  if (t < .38) return arc(.14, .38, -preload, 1);
  if (t < .68) return arc(.38, .68, 1, -.24);
  if (t < .86) return arc(.68, .86, -.24, .075);
  return arc(.86, 1, .075, 0);
}

class _TimerCard extends StatelessWidget {
  final WorkoutSettingsModel model;
  const _TimerCard(this.model);

  @override
  Widget build(BuildContext context) {
    final target = model.jogging ? 1.0 : 0.0;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: target, end: target),
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeInOutCubic,
      builder: (context, t, _) {
        final accent = Color.lerp(_greenStrong, _peachStrong, t)!;
        return _Beat(
          transform: (v, child) {
            final lift = _spring((v - .08) / .92);
            return Transform.translate(
              offset: Offset(0, -12 * lift),
              child: Transform.scale(
                scaleX: 1 + .023 * lift,
                scaleY: 1 + .043 * lift,
                child: child,
              ),
            );
          },
          child: Container(
            key: const ValueKey('timer-card'),
            height: 440,
            padding: const EdgeInsets.fromLTRB(28, 24, 28, 32),
            decoration: BoxDecoration(
              color: Color.lerp(_green, _peach, t),
              borderRadius: BorderRadius.circular(30),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 54,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: Color(0xFFFFF7F1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    model.jogging
                        ? Icons.directions_run
                        : Icons.directions_walk,
                    color: accent,
                    size: 21,
                  ),
                ),
                const Spacer(),
                _Beat(
                  transform: (v, child) {
                    final beat = _spring((v - .16) / .84);
                    return Transform.scale(
                      scaleX: 1 + .115 * beat,
                      scaleY: 1 + .16 * beat,
                      child: Opacity(opacity: .8 + .2 * v, child: child),
                    );
                  },
                  child: Center(
                    child: FittedBox(
                      child: Text(
                        clock(model.remaining),
                        style: TextStyle(
                          color: _ink,
                          fontSize: 138,
                          height: .9,
                          fontWeight: FontWeight.w400,
                          letterSpacing: -5,
                        ),
                      ),
                    ),
                  ),
                ),
                const Spacer(),
                const SizedBox(height: 25),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: _PhaseProgress(
                    key: ValueKey((model.index, model.jogging)),
                    seconds: model.jogging ? model.block.run : model.block.walk,
                    remaining: model.remaining,
                    running: model.running,
                    track: Color.lerp(_greenTrack, _track, t)!,
                    accent: accent,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PhaseProgress extends StatefulWidget {
  const _PhaseProgress({
    super.key,
    required this.seconds,
    required this.remaining,
    required this.running,
    required this.track,
    required this.accent,
  });
  final int seconds, remaining;
  final bool running;
  final Color track, accent;
  @override
  State<_PhaseProgress> createState() => _PhaseProgressState();
}

class _PhaseProgressState extends State<_PhaseProgress>
    with SingleTickerProviderStateMixin {
  late final AnimationController progress = AnimationController(vsync: this);
  @override
  void initState() {
    super.initState();
    sync(reset: true);
  }

  @override
  void didUpdateWidget(_PhaseProgress oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.running != widget.running ||
        oldWidget.remaining != widget.remaining ||
        oldWidget.seconds != widget.seconds) {
      sync(
        reset:
            oldWidget.seconds != widget.seconds ||
            widget.remaining > oldWidget.remaining,
      );
    }
  }

  void sync({required bool reset}) {
    final elapsed = widget.seconds - widget.remaining;
    // Keep fractional progress across pauses. Catch up after a delayed timer tick.
    if (reset ||
        elapsed - progress.value * widget.seconds > 1 ||
        widget.remaining == 0) {
      progress.duration = Duration(seconds: widget.seconds);
      progress.value = elapsed / widget.seconds;
    }
    if (!widget.running) {
      progress.stop();
    } else if (!progress.isAnimating && !progress.isCompleted) {
      progress.forward();
    }
  }

  @override
  void dispose() {
    progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: progress,
    builder: (context, _) => LinearProgressIndicator(
      value: progress.value,
      minHeight: 9,
      backgroundColor: widget.track,
      color: widget.accent,
    ),
  );
}

class _HeartRateCard extends StatelessWidget {
  final HeartMonitor heart;
  const _HeartRateCard(this.heart);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: heart,
      builder: (context, _) => _body(context),
    );
  }

  Widget _body(BuildContext context) {
    return _Beat(
      transform: (v, child) {
        final lift = _spring((v - .18) / .82);
        return Transform.translate(
          offset: Offset(0, -10 * lift),
          child: Transform.scale(
            scaleX: 1 + .018 * lift,
            scaleY: 1 + .032 * lift,
            child: child,
          ),
        );
      },
      child: GestureDetector(
        onTap: () => _pickHeart(context, heart),
        child: Stack(
          children: [
            ExcludeSemantics(
              excluding: !heart.connected,
              child: Container(
                height: 440,

                decoration: BoxDecoration(
                  color: const Color(0xFFFFFCFA),
                  border: Border.all(color: const Color(0xFFE6DCD5)),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (heart.bpm case final bpm?) _HeartGlow(bpm),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(28, 28, 28, 22),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.favorite_border,
                            color: _peachStrong,
                            size: 25,
                          ),
                          const Spacer(),
                          Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Text(
                                    heart.bpm?.toString() ?? '—',
                                    style: TextStyle(
                                      color: heart.bpm == null
                                          ? _ink
                                          : const Color(0xFFC62828),
                                      fontSize: 79,
                                      height: .9,
                                    ),
                                  ),
                                  SizedBox(width: 28),
                                  Text(
                                    'bpm',
                                    style: TextStyle(
                                      color: _muted,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 36),
                          SizedBox(
                            height: 74,
                            width: double.infinity,
                            child: CustomPaint(
                              painter: _HeartRatePainter(heart),
                            ),
                          ),
                          const Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '60 秒前',
                                style: TextStyle(color: _muted, fontSize: 11),
                              ),
                              Text(
                                '现在',
                                style: TextStyle(color: _muted, fontSize: 11),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          _IntensityBar(heart.bpm),
                          const SizedBox(height: 18),
                          const Divider(height: 1, color: Color(0xFFE6DCD5)),
                          const SizedBox(height: 14),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _Metric(
                                label: '平均心率',
                                value: heart.average?.toString() ?? '—',
                              ),
                              SizedBox(height: 28, child: VerticalDivider()),
                              _Metric(
                                label: '最高心率',
                                value: heart.peak?.toString() ?? '—',
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (!heart.connected)
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF1E8),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: const Color(0xFFE6DCD5)),
                  ),
                  child: _Beat(
                    transform: (v, child) => Transform.scale(
                      scale: 1 + .18 * _spring((v - .26) / .74),
                      child: child,
                    ),
                    child: const Icon(
                      Icons.sensors_off_rounded,
                      color: _muted,
                      size: 48,
                      semanticLabel: '未连接心率设备',
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _HeartRatePainter extends CustomPainter {
  final HeartMonitor heart;
  _HeartRatePainter(this.heart);
  @override
  void paint(Canvas canvas, Size size) {
    final now = heart.time.elapsedMilliseconds;
    final pen = Paint()
      ..color = _peachStrong
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    Offset? last;
    int? previous;
    for (final point in heart.points) {
      final age = now - point.ms;
      if (age > 60000) continue;
      final next = Offset(
        size.width * (1 - age / 60000),
        size.height * (1 - _fraction(point.bpm)),
      );
      if (last != null && point.ms - previous! < 5000) {
        canvas.drawLine(last, next, pen);
      } else {
        canvas.drawCircle(next, 2, pen);
      }
      last = next;
      previous = point.ms;
    }
  }

  @override
  bool shouldRepaint(_HeartRatePainter oldDelegate) => true;
}

double _fraction(int bpm) => ((bpm - 40) / 180).clamp(0.0, 1.0);

const _heartColors = [
  Color(0xFFC7D6CD),
  Color(0xFFA9C68F),
  Color(0xFFD6C46F),
  Color(0xFFE29B6A),
  Color(0xFFC8796C),
];

class _HeartGlow extends StatefulWidget {
  const _HeartGlow(this.bpm);
  final int bpm;
  @override
  State<_HeartGlow> createState() => _HeartGlowState();
}

class _HeartGlowState extends State<_HeartGlow>
    with SingleTickerProviderStateMixin {
  late final phase = AnimationController(vsync: this);
  late final opacity = phase.drive(
    TweenSequence<double>([
      for (final pair in [(.22, .88), (.88, .22)])
        TweenSequenceItem(
          tween: Tween(
            begin: pair.$1,
            end: pair.$2,
          ).chain(CurveTween(curve: Curves.easeInOutSine)),
          weight: 1,
        ),
    ]),
  );
  bool reduced = false;

  void sync() {
    if (reduced) {
      phase.value = .4;
      return;
    }
    // One full breath per four beats. Preserve the phase on tempo changes.
    phase.repeat(
      period: Duration(microseconds: (240000000 / widget.bpm).round()),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    reduced = MediaQuery.disableAnimationsOf(context);
    sync();
  }

  @override
  void didUpdateWidget(_HeartGlow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.bpm != widget.bpm) sync();
  }

  @override
  void dispose() {
    phase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final zone = (_fraction(widget.bpm) * _heartColors.length).floor().clamp(
      0,
      _heartColors.length - 1,
    );
    return FadeTransition(
      key: const ValueKey('heart-glow'),
      opacity: opacity,
      child: RepaintBoundary(
        child: TweenAnimationBuilder<Color?>(
          duration: Duration(milliseconds: reduced ? 0 : 360),
          tween: ColorTween(end: _heartColors[zone]),
          builder: (_, color, _) => CustomPaint(painter: _EdgeLight(color!)),
        ),
      ),
    );
  }
}

class _EdgeLight extends CustomPainter {
  const _EdgeLight(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(29),
    );
    canvas.save();
    canvas.clipRRect(rect);
    // Blur an outside ring into the card, leaving its center untouched.
    canvas.drawDRRect(
      rect.inflate(100),
      rect,
      Paint()
        ..color = color
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 24),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_EdgeLight oldDelegate) => oldDelegate.color != color;
}

class _IntensityBar extends StatelessWidget {
  final int? bpm;
  const _IntensityBar(this.bpm);
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Stack(
        alignment: Alignment.center,
        children: [
          Row(
            children: [
              for (final color in _heartColors)
                Expanded(
                  child: Container(
                    height: 6,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
            ],
          ),
          Align(
            alignment: Alignment(2 * _fraction(bpm ?? 40) - 1, 0),
            child: Container(
              width: 4,
              height: 14,
              color: bpm == null ? Colors.transparent : _ink,
            ),
          ),
        ],
      ),
      const SizedBox(height: 6),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (final n in ['40', '130', '220'])
            Text(n, style: TextStyle(color: _muted, fontSize: 11)),
        ],
      ),
    ],
  );
}

class _Metric extends StatelessWidget {
  final String label;
  final String value;
  const _Metric({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(label, style: const TextStyle(color: _muted, fontSize: 12)),
      const SizedBox(height: 8),
      Text(value, style: const TextStyle(color: _ink, fontSize: 18)),
    ],
  );
}

class _IntervalProgress extends StatelessWidget {
  final WorkoutSettingsModel model;
  const _IntervalProgress(this.model);

  @override
  Widget build(BuildContext context) {
    final current = model.index;
    return SizedBox(
      height: 66,
      child: LayoutBuilder(
        builder: (context, bounds) {
          final unit = bounds.maxWidth / model.blocks.length;
          final gap = (unit * .16).clamp(4.0, 10.0);
          return Row(
            spacing: gap,
            children: List.generate(
              model.blocks.length,
              (index) => Expanded(
                child: _Beat(
                  transform: (v, child) {
                    final distance = (index - current).abs();
                    final delay = .06 + .34 * distance / model.blocks.length;
                    final wave = _spring((v - delay) / .60);
                    final active = distance == 0;
                    return Transform.translate(
                      offset: Offset(
                        0,
                        -wave * (active ? 16 : 10) - (active ? 3 * v : 0),
                      ),
                      child: Transform.scale(
                        scaleX: 1 + (active ? .035 : .012) * wave,
                        scaleY: 1 + (active ? .14 : .08) * wave,
                        child: child,
                      ),
                    );
                  },
                  child: _Interval(
                    index: index,
                    current: current,
                    jogging: model.jogging,
                    count: model.blocks.length,
                    block: model.blocks[index],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Interval extends StatelessWidget {
  const _Interval({
    required this.index,
    required this.current,
    required this.count,
    required this.jogging,
    required this.block,
  });

  final int index, current, count;
  final bool jogging;
  final Block block;

  @override
  Widget build(BuildContext context) {
    final active = index == current;
    final past = index < current;
    final ratio = block.run / (block.run + block.walk);
    // The dot sits under the center of the current color, even in walk-only groups.
    final center = jogging ? ratio / 2 : (1 + ratio) / 2;
    const duration = Duration(milliseconds: 360);
    return Semantics(
      selected: active,
      label: '第 ${index + 1} 组，共 $count 组',
      value: [
        if (block.run > 0) '跑步 ${clock(block.run)}',
        '走路 ${clock(block.walk)}',
      ].join('，'),
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedContainer(
            duration: duration,
            curve: Curves.easeOutCubic,
            height: active ? 24 : 14,
            clipBehavior: Clip.antiAlias,
            decoration: const BoxDecoration(
              borderRadius: BorderRadius.all(Radius.circular(12)),
            ),
            child: Row(
              children: [
                if (block.run > 0)
                  Expanded(
                    flex: block.run,
                    child: AnimatedContainer(
                      duration: duration,
                      color: active && jogging
                          ? _peachStrong
                          : past
                          ? Color.lerp(_peach, _peachStrong, .42)
                          : _peach,
                    ),
                  ),
                Expanded(
                  flex: block.walk,
                  child: AnimatedContainer(
                    duration: duration,
                    color: active && !jogging
                        ? _greenStrong
                        : past
                        ? Color.lerp(_green, _greenStrong, .42)
                        : _green,
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 7,
            child: AnimatedAlign(
              alignment: Alignment(2 * center - 1, 0),
              duration: duration,
              curve: Curves.easeInOutCubic,
              child: AnimatedScale(
                scale: active ? 1 : 0,
                duration: duration,
                curve: Curves.easeOutCubic,
                child: AnimatedContainer(
                  duration: duration,
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: jogging ? _peachStrong : _greenStrong,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class SettingsScreen extends StatelessWidget {
  final WorkoutSettingsModel model;

  const SettingsScreen({super.key, required this.model});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListenableBuilder(
        listenable: model,
        builder: (context, _) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 40),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          onPressed: model.started
                              ? null
                              : () => Navigator.of(context).pop(),
                          icon: const Icon(
                            Icons.arrow_back_rounded,
                            color: _ink,
                          ),
                          style: IconButton.styleFrom(
                            backgroundColor: const Color(0xFFFFEBDD),
                          ),
                        ),
                        const SizedBox(width: 16),
                        const Text(
                          '设置',
                          style: TextStyle(
                            color: _ink,
                            fontSize: 30,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const SizedBox(height: 34),
                    _DurationCard(viewModel: SettingsViewModel(model)),
                    const SizedBox(height: 20),
                    _HeartDeviceCard(model.heart),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DurationCard extends StatelessWidget {
  final SettingsViewModel viewModel;

  const _DurationCard({required this.viewModel});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: _peach,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _SettingIcon(icon: Icons.timer_outlined, color: _peachStrong),
              const SizedBox(width: 16),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '设置总时长',
                      style: TextStyle(
                        color: _ink,
                        fontSize: 21,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              AnimatedBuilder(
                animation: viewModel.model,
                builder: (context, _) => Text(
                  '${viewModel.model.totalMinutes}',
                  style: const TextStyle(color: _ink, fontSize: 44),
                ),
              ),
              const SizedBox(width: 5),
              const Text('分钟', style: TextStyle(color: _muted, fontSize: 13)),
            ],
          ),
          const SizedBox(height: 25),
          AnimatedBuilder(
            animation: viewModel.model,
            builder: (context, _) => SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: _peachStrong,
                inactiveTrackColor: _track,
                thumbColor: _peachStrong,
                overlayColor: _peachStrong.withValues(alpha: .12),
                trackHeight: 10,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 11),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 20),
              ),
              child: Slider(
                min: WorkoutSettingsModel.minMinutes.toDouble(),
                max: WorkoutSettingsModel.maxMinutes.toDouble(),
                // 不设置 divisions，避免 Slider 绘制每分钟一个刻度圆点。
                // ViewModel 会将连续滑动值取整为 1 分钟的步进。
                value: viewModel.totalMinutes,
                onChanged: viewModel.updateTotalMinutes,
              ),
            ),
          ),
          const SizedBox(height: 13),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('轻松', style: TextStyle(color: _muted, fontSize: 12)),
              Text('寻常', style: TextStyle(color: _ink, fontSize: 12)),
              Text('最多', style: TextStyle(color: _muted, fontSize: 12)),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeartDeviceCard extends StatelessWidget {
  final HeartMonitor heart;
  const _HeartDeviceCard(this.heart);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: heart,
      builder: (context, _) => _body(context),
    );
  }

  Widget _body(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFCFA),
        border: Border.all(color: const Color(0xFFE6DCD5)),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _SettingIcon(
                icon: Icons.favorite_border_rounded,
                color: _peachStrong,
              ),
              const SizedBox(width: 16),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '配置心率设备',
                      style: TextStyle(
                        color: _ink,
                        fontSize: 21,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: _greenTrack,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  heart.connected
                      ? '已连接'
                      : heart.busy
                      ? '连接中'
                      : '未连接',
                  style: TextStyle(color: _greenStrong, fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _background,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                const Icon(Icons.bluetooth_rounded, color: _muted, size: 25),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    heart.name ?? '蓝牙心率设备',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: _ink, fontSize: 15),
                  ),
                ),
                IconButton.filledTonal(
                  onPressed: () => _pickHeart(context, heart),
                  tooltip: '选择设备',
                  style: IconButton.styleFrom(
                    backgroundColor: _peach,
                    foregroundColor: _peachStrong,
                  ),
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingIcon extends StatelessWidget {
  final IconData icon;
  final Color color;
  const _SettingIcon({required this.icon, required this.color});
  @override
  Widget build(BuildContext context) => Container(
    width: 48,
    height: 48,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: color.withValues(alpha: .12),
      shape: BoxShape.circle,
    ),
    child: Icon(icon, color: color, size: 25),
  );
}

class _Controls extends StatelessWidget {
  final WorkoutSettingsModel model;
  const _Controls(this.model);
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          onPressed: model.started && !model.finishing
              ? () => model.finish(context)
              : null,
          icon: Icon(Icons.undo, color: _muted, size: 24),
        ),
        const SizedBox(width: 48),
        Flexible(
          child: SizedBox(
            width: 244,
            height: 60,
            child: _Beat(
              transform: (v, child) {
                final bounce = _spring(v, preload: 1.25);
                return Transform.translate(
                  offset: Offset(0, -3 * bounce),
                  child: Transform.scale(
                    scaleX: 1 + .074 * bounce,
                    scaleY: 1 + .135 * bounce,
                    child: child,
                  ),
                );
              },
              child: FilledButton.icon(
                onPressed: model.finishing ? null : () => model.toggle(context),
                icon: AnimatedIcon(
                  icon: AnimatedIcons.play_pause,
                  progress: _Timeline.of(context).drive(
                    CurveTween(
                      curve: const Interval(
                        0,
                        .85,
                        curve: Curves.easeInOutCubic,
                      ),
                    ),
                  ),
                  color: Colors.white,
                ),
                label: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 280),
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween(
                        begin: const Offset(0, .35),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
                  child: Text(
                    model.running
                        ? '暂停训练'
                        : model.started
                        ? '继续训练'
                        : '开始训练',

                    key: ValueKey((model.running, model.started)),
                    style: TextStyle(color: Colors.white, fontSize: 15),
                  ),
                ),
                style: ButtonStyle(
                  backgroundColor: const WidgetStatePropertyAll(_peachStrong),
                  shape: WidgetStatePropertyAll(
                    RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(22),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 48),
        IconButton(
          onPressed: model.running ? () => model.skip(context) : null,
          icon: Icon(Icons.skip_next, color: _muted, size: 24),
        ),
      ],
    );
  }
}

Future<void> _pickHeart(BuildContext context, HeartMonitor heart) async {
  if (!heart.connected && !heart.busy) heart.scan();
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: _background,
    showDragHandle: true,
    useSafeArea: true,
    builder: (context) => SafeArea(
      top: false,
      child: ListenableBuilder(
        listenable: heart,
        builder: (context, _) {
          final message = switch (heart.state) {
            'bluetooth' => '蓝牙已关闭',
            'location' => '请开启定位服务',
            'permission' => '请允许蓝牙扫描和连接',
            'unsupported' => '此设备不支持蓝牙心率',
            'failed' => '连接或扫描失败',
            'lost' => '连接已断开',
            'done' when heart.devices.isEmpty => '未发现心率设备',
            _ => null,
          };
          final settings = [
            'permission',
            'bluetooth',
            'location',
          ].contains(heart.state);
          return ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            children: [
              if (heart.connected || heart.state == 'connecting')
                ListTile(
                  leading: Icon(
                    heart.connected
                        ? Icons.bluetooth_connected_rounded
                        : Icons.bluetooth_searching_rounded,
                    color: _greenStrong,
                  ),
                  title: Text(
                    heart.name ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: heart.bpm == null ? null : Text('${heart.bpm} bpm'),
                  trailing: IconButton.filledTonal(
                    tooltip: '断开',
                    onPressed: () {
                      heart.disconnect();
                      Navigator.pop(context);
                    },
                    icon: const Icon(Icons.link_off_rounded),
                  ),
                )
              else ...[
                Row(
                  children: [
                    const Icon(
                      Icons.bluetooth_searching_rounded,
                      color: _peachStrong,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: message == null
                          ? const SizedBox.shrink()
                          : Text(message, style: const TextStyle(color: _ink)),
                    ),
                    if (settings)
                      IconButton(
                        tooltip: '系统设置',
                        onPressed: heart.settings,
                        icon: const Icon(Icons.settings_outlined),
                      ),
                    if (!heart.busy && heart.state != 'unsupported')
                      IconButton.filledTonal(
                        tooltip: '重新扫描',
                        onPressed: heart.scan,
                        icon: const Icon(Icons.refresh_rounded),
                      ),
                  ],
                ),
                for (final item in heart.devices.entries)
                  ListTile(
                    leading: const Icon(
                      Icons.favorite_border_rounded,
                      color: _peachStrong,
                    ),
                    title: Text(
                      item.value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle:
                        heart.devices.values
                                .where((n) => n == item.value)
                                .length >
                            1
                        ? Text(item.key)
                        : null,
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => heart.connect(item.key),
                  ),
              ],
              if (heart.busy)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: LinearProgressIndicator(
                    color: _peachStrong,
                    backgroundColor: _track,
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );
  heart.stop();
}

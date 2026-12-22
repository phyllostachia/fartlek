part of 'main.dart';

typedef _Reading = ({int ms, int bpm, int segment});

class _SummaryPage extends StatelessWidget {
  const _SummaryPage({
    required this.seconds,
    required this.run,
    required this.goal,
    required this.ended,
    required this.samples,
    required this.average,
    required this.peak,
  });
  final int seconds, run, goal;
  final int? average, peak;
  final DateTime ended;
  final List<_Reading> samples;

  @override
  Widget build(BuildContext context) {
    final progress = seconds / goal;
    final walk = seconds - run;
    return Scaffold(
      backgroundColor: _background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  sliver: SliverList.list(
                    children: [
                      Row(
                        children: [
                          const Text(
                            '训练总结',
                            style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w600,
                              color: _ink,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            '${ended.month}月${ended.day}日',
                            style: const TextStyle(color: _muted),
                          ),
                          const Spacer(),
                          IconButton.filledTonal(
                            tooltip: '关闭',
                            style: IconButton.styleFrom(
                              backgroundColor: _greenTrack,
                              foregroundColor: _ink,
                            ),
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: _peach,
                          borderRadius: BorderRadius.circular(30),
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        '运动时长',
                                        style: TextStyle(
                                          color: _ink,
                                          fontSize: 14,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          clock(seconds),
                                          style: const TextStyle(
                                            color: _ink,
                                            fontSize: 62,
                                            height: 1.1,
                                            letterSpacing: -2,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                SizedBox.square(
                                  dimension: 82,
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      Positioned.fill(
                                        child: TweenAnimationBuilder<double>(
                                          duration: const Duration(
                                            milliseconds: 780,
                                          ),
                                          curve: Curves.easeOutCubic,
                                          tween: Tween(begin: 0, end: progress),
                                          builder: (_, v, _) =>
                                              CircularProgressIndicator(
                                                value: v,
                                                strokeWidth: 7,
                                                strokeCap: StrokeCap.round,
                                                color: _peachStrong,
                                                backgroundColor: _background,
                                              ),
                                        ),
                                      ),
                                      Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            '${(progress * 100).floor()}%',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 19,
                                              color: _ink,
                                            ),
                                          ),
                                          const Text(
                                            '完成度',
                                            style: TextStyle(
                                              color: _ink,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 24),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: SizedBox(
                                height: 10,
                                child: Row(
                                  children: [
                                    if (run > 0)
                                      Expanded(
                                        flex: run,
                                        child: const ColoredBox(
                                          color: _peachStrong,
                                          child: SizedBox.expand(),
                                        ),
                                      ),
                                    if (walk > 0)
                                      Expanded(
                                        flex: walk,
                                        child: const ColoredBox(
                                          color: _greenStrong,
                                          child: SizedBox.expand(),
                                        ),
                                      ),
                                    if (seconds == 0)
                                      const Expanded(
                                        child: ColoredBox(
                                          color: _track,
                                          child: SizedBox.expand(),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                _stat(
                                  '跑步',
                                  clock(run),
                                  Icons.directions_run_rounded,
                                  _peachStrong,
                                ),
                                _stat(
                                  '步行',
                                  clock(walk),
                                  Icons.directions_walk_rounded,
                                  _greenStrong,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFFCFA),
                          border: Border.all(color: const Color(0xFFE6DCD5)),
                          borderRadius: BorderRadius.circular(30),
                        ),
                        child: Column(
                          children: [
                            const Row(
                              children: [
                                Icon(
                                  Icons.favorite_border_rounded,
                                  color: _peachStrong,
                                  size: 22,
                                ),
                                SizedBox(width: 8),
                                Text(
                                  '全程心率',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                    color: _ink,
                                  ),
                                ),
                                Spacer(),
                                Text(
                                  'bpm',
                                  style: TextStyle(color: _muted, fontSize: 12),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            Row(
                              children: [
                                _stat(
                                  '平均心率',
                                  average?.toString() ?? '—',
                                  null,
                                  _ink,
                                ),
                                _stat(
                                  '最高心率',
                                  peak?.toString() ?? '—',
                                  null,
                                  _ink,
                                ),
                              ],
                            ),
                            const SizedBox(height: 20),
                            SizedBox(
                              width: double.infinity,
                              height: 142,
                              child: CustomPaint(
                                painter: _SessionChart(samples, seconds),
                                child: samples.isEmpty
                                    ? const Center(
                                        child: Text(
                                          '未记录心率',
                                          style: TextStyle(
                                            color: _muted,
                                            backgroundColor: Color(0xFFFFFCFA),
                                          ),
                                        ),
                                      )
                                    : null,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                for (final sec in [
                                  0,
                                  if (seconds > 1) seconds ~/ 2,
                                  seconds,
                                ])
                                  Text(
                                    clock(sec),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: _muted,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 26, 20, 24),
                    child: !qualifiesForHistory(seconds)
                        ? Align(
                            alignment: Alignment.bottomCenter,
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(56),
                                backgroundColor: _peachStrong,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(22),
                                ),
                              ),
                              onPressed: () => Navigator.pop(context),
                              child: const Text('完成'),
                            ),
                          )
                        : Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              const Text(
                                '您运动感受如何？',
                                style: TextStyle(
                                  color: _ink,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Row(
                                children: [
                                  for (final (i, icon) in [
                                    Icons.sentiment_very_satisfied_rounded,
                                    Icons.sentiment_neutral_rounded,
                                    Icons.sentiment_very_dissatisfied_rounded,
                                  ].indexed)
                                    Expanded(
                                      child: Padding(
                                        padding: EdgeInsets.only(
                                          left: i == 0 ? 0 : 5,
                                          right: i == 2 ? 0 : 5,
                                        ),
                                        child: FilledButton(
                                          style: FilledButton.styleFrom(
                                            backgroundColor: [
                                              _greenTrack,
                                              _peach,
                                              _track,
                                            ][i],
                                            foregroundColor: _ink,
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 14,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(24),
                                            ),
                                          ),
                                          onPressed: () =>
                                              Navigator.pop(context, i),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(icon, size: 34),
                                              const SizedBox(height: 5),
                                              Text(['轻松', '适中', '吃力'][i]),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _stat(String title, String value, IconData? icon, Color color) =>
      Expanded(
        child: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, color: color, size: 22),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(color: _ink, fontSize: 13),
                    ),
                    Text(
                      value,
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 24,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
}

class _SessionChart extends CustomPainter {
  _SessionChart(this.samples, this.seconds);
  final List<_Reading> samples;
  final int seconds;
  @override
  void paint(Canvas canvas, Size size) {
    var low = 300, high = 0;
    for (final p in samples) {
      if (p.bpm < low) low = p.bpm;
      if (p.bpm > high) high = p.bpm;
    }
    final bottom = ((low - 4) ~/ 10 * 10).clamp(0, 300);
    final step = ((high + 4 - bottom) / 30).ceil().clamp(1, 20) * 10;
    final plot = Rect.fromLTRB(0, 8, size.width - 32, size.height - 8);
    final grid = Paint()..color = const Color(0xFFF0ECE8);
    for (int i = 0; i <= 3; i++) {
      final y = plot.bottom - plot.height * i / 3;
      canvas.drawLine(
        Offset(0, y),
        Offset(samples.isEmpty ? size.width : plot.right, y),
        grid,
      );
      if (samples.isNotEmpty) {
        final label = TextPainter(
          text: TextSpan(
            text: '${bottom + i * step}',
            style: const TextStyle(color: _muted, fontSize: 11),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        label.paint(
          canvas,
          Offset(size.width - label.width, y - label.height / 2),
        );
        label.dispose();
      }
    }
    if (samples.isEmpty) return;
    final line = Paint()
      ..color = _peachStrong
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [_peach, _peach.withValues(alpha: 0)],
      ).createShader(plot);
    final span = seconds > 0 ? seconds * 1000 : 1000;
    Offset point(_Reading p) => Offset(
      plot.width * (p.ms / span).clamp(0, 1),
      plot.bottom - plot.height * (p.bpm - bottom) / (step * 3),
    );
    for (int start = 0; start < samples.length;) {
      var end = start;
      final first = point(samples[start]);
      final path = Path()..moveTo(first.dx, first.dy);
      while (end + 1 < samples.length &&
          samples[end + 1].segment == samples[end].segment &&
          samples[end + 1].ms - samples[end].ms < 6000) {
        final next = point(samples[++end]);
        path.lineTo(next.dx, next.dy);
      }
      final last = point(samples[end]);
      if (end == start) {
        canvas.drawCircle(first, 2.5, Paint()..color = _peachStrong);
      } else {
        canvas.drawPath(
          Path.from(path)
            ..lineTo(last.dx, plot.bottom)
            ..lineTo(first.dx, plot.bottom)
            ..close(),
          fill,
        );
        canvas.drawPath(path, line);
      }
      start = end + 1;
    }
  }

  @override
  bool shouldRepaint(_SessionChart oldDelegate) =>
      oldDelegate.samples != samples || oldDelegate.seconds != seconds;
}

import 'package:material_ui/material_ui.dart';

const _background = Color(0xFFFFF8F3);
const _ink = Color(0xFF3C332D);
const _muted = Color(0xFF84786E);
const _peach = Color(0xFFFFD9C2);
const _peachStrong = Color(0xFFA6532A);
const _track = Color(0xFFF0D0BA);
const _green = Color(0xFFB6CCA5);

void main() {
  runApp(const FartlekApp());
}

class WorkoutSettingsModel extends ChangeNotifier {
  WorkoutSettingsModel({int totalMinutes = 25})
    : _totalMinutes = totalMinutes.clamp(minMinutes, maxMinutes);

  static const minMinutes = 10;
  static const maxMinutes = 50;
  int _totalMinutes;

  int get totalMinutes => _totalMinutes;

  void setTotalMinutes(double value) {
    final minutes = value.round().clamp(minMinutes, maxMinutes);
    if (minutes == _totalMinutes) return;
    _totalMinutes = minutes;
    notifyListeners();
  }
}

class SettingsViewModel {
  final WorkoutSettingsModel model;

  SettingsViewModel(this.model);

  double get totalMinutes => model.totalMinutes.toDouble();
  void updateTotalMinutes(double value) => model.setTotalMinutes(value);
}

class FartlekApp extends StatefulWidget {
  const FartlekApp({super.key});

  @override
  State<FartlekApp> createState() => _FartlekAppState();
}

class _FartlekAppState extends State<FartlekApp> {
  final settings = WorkoutSettingsModel();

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
      body: SafeArea(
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
                  child: Column(
                    children: [
                      _Header(model: model),
                      const SizedBox(height: 38),
                      compact
                          ? const Column(
                              children: [
                                _TimerCard(),
                                SizedBox(height: 20),
                                _HeartRateCard(),
                              ],
                            )
                          : const Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(flex: 2, child: _TimerCard()),
                                SizedBox(width: 20),
                                Expanded(child: _HeartRateCard()),
                              ],
                            ),
                      const SizedBox(height: 34),
                      const _IntervalProgress(),
                      const SizedBox(height: 34),
                      const _Controls(),
                    ],
                  ),
                ),
              ),
            );
          },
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
          IconButton(
            tooltip: '设置',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => SettingsScreen(model: model)),
            ),
            icon: const Icon(Icons.tune_rounded, color: _ink, size: 24),
            style: IconButton.styleFrom(
              backgroundColor: const Color(0xFFFFEBDD),
              padding: const EdgeInsets.all(12),
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              const Text('总用时', style: TextStyle(color: _muted, fontSize: 13)),
              const SizedBox(width: 24),
              const Text('01:24', style: TextStyle(color: _ink, fontSize: 27)),
              const SizedBox(width: 18),
              Text(
                '/ ${model.totalMinutes.toString().padLeft(2, '0')}:00',
                style: const TextStyle(color: _muted, fontSize: 13),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TimerCard extends StatelessWidget {
  const _TimerCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 440,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: _peach,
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
            child: const Icon(
              Icons.directions_run,
              color: _peachStrong,
              size: 21,
            ),
          ),
          const Spacer(),
          Center(
            child: FittedBox(
              child: Text(
                '01:36',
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
          const SizedBox(height: 30),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              Text('•  跑步 3:00', style: TextStyle(color: _ink, fontSize: 13)),
              SizedBox(width: 38),
              Text(
                '—   走路 2:00',
                style: TextStyle(color: _muted, fontSize: 13),
              ),
            ],
          ),
          const Spacer(),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: const [
              Text('本区间已完成', style: TextStyle(color: _muted, fontSize: 13)),
              Text(
                '01:24 / 05:00',
                style: TextStyle(color: _ink, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 17),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: .32,
              minHeight: 9,
              backgroundColor: _track,
              valueColor: const AlwaysStoppedAnimation(_peachStrong),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeartRateCard extends StatelessWidget {
  const _HeartRateCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 440,
      padding: const EdgeInsets.fromLTRB(28, 28, 28, 22),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFCFA),
        border: Border.all(color: const Color(0xFFE6DCD5)),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.favorite_border, color: _peachStrong, size: 25),
          const Spacer(),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: const [
              Text(
                '142',
                style: TextStyle(color: _ink, fontSize: 79, height: .9),
              ),
              SizedBox(width: 28),
              Text('bpm', style: TextStyle(color: _muted, fontSize: 13)),
            ],
          ),
          const SizedBox(height: 36),
          SizedBox(
            height: 74,
            child: CustomPaint(painter: _HeartRatePainter()),
          ),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('60 秒前', style: TextStyle(color: _muted, fontSize: 11)),
              Text('现在', style: TextStyle(color: _muted, fontSize: 11)),
            ],
          ),
          const SizedBox(height: 18),
          const _IntensityBar(),
          const SizedBox(height: 18),
          const Divider(height: 1, color: Color(0xFFE6DCD5)),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: const [
              _Metric(label: '平均心率', value: '132 bpm'),
              SizedBox(height: 28, child: VerticalDivider()),
              _Metric(label: '最高心率', value: '149 bpm'),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeartRatePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFC2754E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final points = [
      0.0,
      .1,
      .06,
      .24,
      .15,
      .29,
      .19,
      .34,
      .25,
      .42,
      .3,
      .47,
      .38,
      .53,
      .45,
      .63,
      .52,
      .44,
      .58,
      .51,
      .68,
      .49,
      .61,
      .55,
      .7,
      .57,
      .76,
      .62,
      .73,
      .6,
      .68,
      .56,
      .66,
      .53,
      .72,
      .6,
      .77,
      .68,
      .82,
      .68,
      .76,
      .62,
      .8,
      .7,
      .85,
      .72,
      .8,
      .65,
    ];
    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final point = Offset(
        size.width * i / (points.length - 1),
        size.height - points[i] * size.height,
      );
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    final gridPaint = Paint()..color = const Color(0xFFE6DCD5);
    canvas.drawLine(
      Offset(0, size.height * .15),
      Offset(size.width, size.height * .15),
      gridPaint,
    );
    canvas.drawLine(
      Offset(0, size.height * .83),
      Offset(size.width, size.height * .83),
      gridPaint,
    );
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _IntensityBar extends StatelessWidget {
  const _IntensityBar();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: _segment(const Color(0xFFC7D6CD))),
            Expanded(child: _segment(const Color(0xFFA9C68F))),
            Expanded(child: _segment(const Color(0xFFD6C46F), marker: true)),
            Expanded(child: _segment(const Color(0xFFE29B6A))),
            Expanded(child: _segment(const Color(0xFFC8796C))),
          ],
        ),
        const SizedBox(height: 10),
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('舒缓', style: TextStyle(color: _muted, fontSize: 11)),
            Text('有氧', style: TextStyle(color: _muted, fontSize: 11)),
            Text('高强度', style: TextStyle(color: _muted, fontSize: 11)),
          ],
        ),
      ],
    );
  }

  Widget _segment(Color color, {bool marker = false}) => Stack(
    clipBehavior: Clip.none,
    children: [
      Container(
        height: 6,
        margin: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
      if (marker)
        Positioned(
          right: 1,
          top: -4,
          child: Container(width: 4, height: 14, color: _ink),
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
  const _IntervalProgress();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        const Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            _Legend(color: _peach, label: '跑步'),
            SizedBox(width: 18),
            _Legend(color: _green, label: '走路'),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: List.generate(
            5,
            (index) => Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: index == 4 ? 0 : 10),
                child: _Interval(index: index, active: index == 0),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final String label;
  const _Legend({required this.color, required this.label});
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 7,
        height: 7,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
      const SizedBox(width: 5),
      Text(label, style: const TextStyle(color: _muted, fontSize: 11)),
    ],
  );
}

class _Interval extends StatelessWidget {
  final int index;
  final bool active;
  const _Interval({required this.index, required this.active});
  @override
  Widget build(BuildContext context) => Container(
    height: 66,
    padding: const EdgeInsets.fromLTRB(12, 10, 12, 13),
    decoration: BoxDecoration(
      color: active ? _background : const Color(0xFFF0ECE8),
      border: Border.all(
        color: active ? const Color(0xFFD28A5E) : Colors.transparent,
      ),
      borderRadius: BorderRadius.circular(13),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '0${index + 1}',
          style: const TextStyle(color: _muted, fontSize: 11),
        ),
        const Spacer(),
        Row(
          children: [
            Expanded(
              flex: active ? 2 : 4,
              child: Container(
                height: 7,
                decoration: BoxDecoration(
                  color: active ? _peachStrong : _peach,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            const SizedBox(width: 3),
            Expanded(
              child: Container(
                height: 7,
                decoration: BoxDecoration(
                  color: _peach,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Container(
                height: 7,
                decoration: BoxDecoration(
                  color: _green,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class SettingsScreen extends StatelessWidget {
  final WorkoutSettingsModel model;

  const SettingsScreen({super.key, required this.model});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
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
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.arrow_back_rounded, color: _ink),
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
                  const _HeartDeviceCard(),
                ],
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
              Text('耐力', style: TextStyle(color: _muted, fontSize: 12)),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeartDeviceCard extends StatelessWidget {
  const _HeartDeviceCard();

  @override
  Widget build(BuildContext context) {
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
                  color: const Color(0xFFEAF1E5),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  '未连接',
                  style: TextStyle(color: Color(0xFF668259), fontSize: 12),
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
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '蓝牙心率设备',
                        style: TextStyle(color: _ink, fontSize: 15),
                      ),
                    ],
                  ),
                ),
                OutlinedButton(
                  onPressed: null,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _peachStrong,
                    side: const BorderSide(color: _peachStrong),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  child: const Text('选择设备'),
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
  const _Controls();
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          onPressed: null,
          icon: Icon(Icons.undo, color: _muted, size: 24),
        ),
        const SizedBox(width: 48),
        SizedBox(
          width: 244,
          height: 60,
          child: FilledButton.icon(
            onPressed: null,
            icon: const Icon(Icons.pause, color: Colors.white),
            label: const Text(
              '暂停训练',
              style: TextStyle(color: Colors.white, fontSize: 15),
            ),
            style: ButtonStyle(
              backgroundColor: const WidgetStatePropertyAll(_peachStrong),
              shape: WidgetStatePropertyAll(
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
              ),
            ),
          ),
        ),
        const SizedBox(width: 48),
        IconButton(
          onPressed: null,
          icon: Icon(Icons.skip_next, color: _muted, size: 24),
        ),
      ],
    );
  }
}

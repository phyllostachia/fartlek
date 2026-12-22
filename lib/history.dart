part of 'main.dart';

class _HistoryPage extends StatefulWidget {
  const _HistoryPage(this.store);
  final WorkoutStore store;
  @override
  State<_HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<_HistoryPage> {
  final expanded = <int, SessionDetail>{};
  @override
  Widget build(BuildContext context) {
    final records = widget.store.history;
    return Scaffold(
      backgroundColor: _background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: '返回',
                        onPressed: () => Navigator.pop(context),
                        style: IconButton.styleFrom(
                          backgroundColor: const Color(0xFFFFEBDD),
                        ),
                        icon: const Icon(Icons.arrow_back_rounded, color: _ink),
                      ),
                      const SizedBox(width: 16),
                      const Text(
                        '历史记录',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w600,
                          color: _ink,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: records.isEmpty
                      ? const Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.history_rounded,
                                size: 52,
                                color: _muted,
                              ),
                              SizedBox(height: 12),
                              Text('暂无训练记录', style: TextStyle(color: _muted)),
                            ],
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                          itemCount: records.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 14),
                          itemBuilder: (context, i) {
                            final index = records.length - 1 - i;
                            final entry = records[index];
                            return _HistoryCard(
                              entry: entry,
                              detail: expanded[index],
                              toggle: () {
                                try {
                                  final detail = expanded.containsKey(index)
                                      ? null
                                      : widget.store.details(entry);
                                  setState(() {
                                    if (detail == null) {
                                      expanded.remove(index);
                                    } else {
                                      expanded[index] = detail;
                                    }
                                  });
                                } catch (_) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('无法读取训练详情')),
                                  );
                                }
                              },
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({
    required this.entry,
    required this.detail,
    required this.toggle,
  });
  final Session entry;
  final SessionDetail? detail;
  final VoidCallback toggle;
  static const motion = Duration(milliseconds: 350);
  @override
  Widget build(BuildContext context) {
    final open = detail != null;
    final date = DateTime.fromMillisecondsSinceEpoch(entry.date);
    String two(int v) => v.toString().padLeft(2, '0');
    return Material(
      color: const Color(0xFFFFFCFA),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(26),
        side: const BorderSide(color: Color(0xFFE6DCD5)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        button: true,
        expanded: open,
        child: InkWell(
          onTap: toggle,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${date.year}年${date.month}月${date.day}日  ${two(date.hour)}:${two(date.minute)}',
                        style: const TextStyle(fontSize: 13, color: _muted),
                      ),
                    ),
                    AnimatedRotation(
                      turns: open ? .5 : 0,
                      duration: motion,
                      curve: Curves.easeInOutCubic,
                      child: const Icon(
                        Icons.expand_more_rounded,
                        color: _muted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: FittedBox(
                        alignment: Alignment.centerLeft,
                        fit: BoxFit.scaleDown,
                        child: Text(
                          clock(entry.seconds),
                          style: const TextStyle(
                            fontSize: 34,
                            height: 1.1,
                            letterSpacing: -1,
                            color: _ink,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (entry.average != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _peach,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.favorite_rounded,
                              color: _peachStrong,
                              size: 16,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${entry.average} bpm',
                              style: const TextStyle(color: _ink, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                // Anchor the header. Only the available height changes, never the
                // width, scale or position of the content inside the card.
                AnimatedSize(
                  duration: motion,
                  curve: Curves.easeInOutCubic,
                  alignment: Alignment.topCenter,
                  child: open
                      ? _details(detail!)
                      : const SizedBox(width: double.infinity, height: 0),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _details(SessionDetail data) {
    final run = data.run;
    final effort = entry.effort;
    final feeling = switch (effort) {
      0 => '轻松',
      1 => '适中',
      2 => '吃力',
      _ => '—',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(height: 32, color: Color(0xFFE6DCD5)),
        _pair(
          '计划时长',
          clock(entry.minutes * 60),
          '完成度',
          '${entry.seconds * 100 ~/ (entry.minutes * 60)}%',
        ),
        const SizedBox(height: 18),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 8,
            child: Row(
              children: [
                if (run > 0)
                  Expanded(
                    flex: run,
                    child: Container(color: _peachStrong),
                  ),
                if (run < entry.seconds)
                  Expanded(
                    flex: entry.seconds - run,
                    child: Container(color: _greenStrong),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        _pair('跑步', clock(run), '步行', clock(entry.seconds - run)),
        const SizedBox(height: 18),
        _pair(
          '平均心率',
          entry.average == null ? '—' : '${entry.average} bpm',
          '最高心率',
          entry.peak == null ? '—' : '${entry.peak} bpm',
        ),
        if (data.samples.isNotEmpty) ...[
          const SizedBox(height: 16),
          SizedBox(
            height: 118,
            child: CustomPaint(
              painter: _SessionChart(data.samples, entry.seconds),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final t in [0, entry.seconds ~/ 2, entry.seconds])
                Text(
                  clock(t),
                  style: const TextStyle(fontSize: 11, color: _muted),
                ),
            ],
          ),
        ],
        const Divider(height: 32, color: Color(0xFFE6DCD5)),
        _pair('训练等级', '${entry.level + 5} / 9', '运动感受', feeling),
      ],
    );
  }

  Widget _pair(String left, String a, String right, String b) => Row(
    children: [
      for (final (name, value) in [(left, a), (right, b)])
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: const TextStyle(color: _muted, fontSize: 12)),
              const SizedBox(height: 3),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  style: const TextStyle(fontSize: 19, color: _ink),
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

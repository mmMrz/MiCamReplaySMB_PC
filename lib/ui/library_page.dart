import 'package:material_ui/material_ui.dart';

import '../app/player_controller.dart';
import '../app/session_controller.dart';
import '../domain/naming.dart';
import '../domain/time_axis.dart';
import 'app_theme.dart';
import 'player_panel.dart';
import 'settings_page.dart';

class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key, required this.controller});
  final SessionController controller;

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

/// 当前正在播放的一小时。每次换小时都新建控制器，交给 [PlayerPanel] 托管生命周期。
class _ActiveHour {
  const _ActiveHour({
    required this.player,
    required this.clips,
    required this.mac,
    required this.hourDir,
    required this.hourStart,
  });
  final PlayerController player;
  final List<ClipRecord> clips;
  final String mac;
  final String hourDir;
  final int hourStart;
}

class _LibraryPageState extends State<LibraryPage> {
  late DateTime _month;
  bool _openingHour = false;
  _ActiveHour? _active;

  SessionController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    final date = _controller.selectedDate ?? DateTime.now();
    _month = DateTime(date.year, date.month);
    // 进入主界面后自动播最近一天的最新一小时；等首帧结束再触发，避免在 build 中改状态。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _autoPlayClosest();
    });
  }

  int _key(DateTime date) => date.year * 10000 + date.month * 100 + date.day;

  /// 换日期/设备时先停掉当前播放：旧小时的片段列表已经不再对应当前选择。
  void _closePlayer() {
    if (_active != null) setState(() => _active = null);
  }

  Future<void> _selectDate(DateTime day) async {
    _closePlayer();
    await _controller.selectDate(day);
    if (!mounted) return;
    final hours = _controller.hoursFor(day);
    if (hours.isEmpty) return;
    // 选完日期直接播当天第一个时段，省一次点击。
    await _selectHour(hours.first);
  }

  /// 首次进入主界面：自动选中离现在最近的日期并播当天最晚的一小时。
  Future<void> _autoPlayClosest() async {
    // 未连接时（例如界面测试）没有真实录像，不做任何自动操作。
    if (!_controller.connected) return;
    await _playClosest();
  }

  Future<void> _selectHour(String dir) async {
    if (_openingHour) return;
    final start = parseHourDir(dir);
    if (start == null) return;
    if (_active?.hourStart == start) return;
    _openingHour = true;
    try {
      await _controller.selectHour(dir);
      if (!mounted) return;
      final clips = _controller.clips;
      if (clips.isEmpty) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('这一小时没有可播放的片段。')));
        return;
      }
      final mac = _controller.device;
      if (mac == null) return;
      final player = _controller.createPlayerController();
      setState(() {
        _active = _ActiveHour(
          player: player,
          clips: clips,
          mac: mac,
          hourDir: dir,
          hourStart: start,
        );
      });
    } on SessionFailure catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('打开这一小时失败：$e')));
      }
    } finally {
      _openingHour = false;
    }
  }

  Future<void> _refresh() async {
    _closePlayer();
    try {
      await _controller.loadDevices(preferredDevice: _controller.device);
      if (!mounted) return;
      final date = _controller.selectedDate;
      if (date != null) {
        setState(() => _month = DateTime(date.year, date.month));
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('刷新失败：$e')));
    }
  }

  Future<void> _disconnect() async {
    await _controller.disconnect();
    if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
  }

  /// 跳到离现在最近的日期并直接播当天最晚一小时；按钮点击时无录像给明确提示。
  Future<void> _jumpToLatest() => _playClosest(notifyEmpty: true);

  Future<void> _playClosest({bool notifyEmpty = false}) async {
    final keys = _controller.hoursByDate.keys;
    if (keys.isEmpty) {
      if (notifyEmpty && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('这台摄像头还没有录像。')));
      }
      return;
    }
    final now = DateTime.now();
    final date = keys
        .map((key) => DateTime(key ~/ 10000, key ~/ 100 % 100, key % 100))
        .reduce(
          (a, b) =>
              b.difference(now).inDays.abs() < a.difference(now).inDays.abs()
              ? b
              : a,
        );
    _closePlayer();
    await _controller.selectDate(date);
    if (!mounted) return;
    setState(() => _month = DateTime(date.year, date.month));
    final hours = _controller.hoursFor(date);
    if (hours.isEmpty) return;
    await _selectHour(hours.last);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      titleSpacing: 20,
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: AppColors.mintDeep,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: AppColors.mint.withValues(alpha: 0.35)),
            ),
            child: const Icon(
              Icons.videocam_outlined,
              size: 17,
              color: AppColors.mint,
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('米家回看'),
              Text('录像浏览', style: Theme.of(context).textTheme.labelSmall),
            ],
          ),
        ],
      ),
      actions: [
        _DeviceSelector(
          controller: _controller,
          onChanged: () {
            _closePlayer();
            final date = _controller.selectedDate;
            if (date != null) {
              setState(() => _month = DateTime(date.year, date.month));
            }
          },
        ),
        IconButton(
          tooltip: '回到最近录像',
          onPressed: _jumpToLatest,
          icon: const Icon(Icons.event_available_outlined),
        ),
        IconButton(
          tooltip: '刷新',
          onPressed: _controller.busy ? null : _refresh,
          icon: const Icon(Icons.refresh),
        ),
        IconButton(
          tooltip: '设置',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => SettingsPage(controller: _controller),
            ),
          ),
          icon: const Icon(Icons.settings_outlined),
        ),
        const SizedBox(width: 4),
        const VerticalDivider(width: 1, indent: 14, endIndent: 14),
        IconButton(
          tooltip: '断开连接',
          onPressed: _disconnect,
          icon: const Icon(Icons.link_off),
        ),
        const SizedBox(width: 10),
      ],
      bottom: _controller.busy
          ? const PreferredSize(
              preferredSize: Size.fromHeight(2),
              child: LinearProgressIndicator(minHeight: 2),
            )
          : null,
    ),
    body: AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final date = _controller.selectedDate;
        final hours = _controller.hoursFor(date);
        return Stack(
          children: [
            const Positioned.fill(child: _LibraryBackdrop()),
            Column(
              children: [
                if (_controller.error != null)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(20, 8, 12, 8),
                    decoration: BoxDecoration(
                      color: AppColors.danger.withValues(alpha: 0.08),
                      border: const Border(
                        bottom: BorderSide(color: AppColors.border),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.error_outline,
                          size: 17,
                          color: AppColors.danger,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _controller.error!,
                            style: const TextStyle(
                              color: AppColors.danger,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: '关闭',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.close, size: 16),
                          onPressed: _controller.clearError,
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          width: MediaQuery.sizeOf(context).width < 1000
                              ? 300
                              : 344,
                          child: _CalendarPanel(
                            month: _month,
                            selectedDate: date,
                            controller: _controller,
                            onPrevMonth: () => setState(
                              () => _month = DateTime(
                                _month.year,
                                _month.month - 1,
                              ),
                            ),
                            onNextMonth: () => setState(
                              () => _month = DateTime(
                                _month.year,
                                _month.month + 1,
                              ),
                            ),
                            onToday: () {
                              final now = DateTime.now();
                              setState(
                                () => _month = DateTime(now.year, now.month),
                              );
                              if (_controller.hoursByDate.containsKey(
                                _key(now),
                              )) {
                                _selectDate(now);
                              }
                            },
                            onSelectDate: _selectDate,
                            dayKey: _key,
                          ),
                        ),
                        const SizedBox(width: 18),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _DayHeader(date: date, hourCount: hours.length),
                              const SizedBox(height: 10),
                              _HourStrip(
                                hours: hours,
                                selectedHour: _controller.selectedHour,
                                onPick: _selectHour,
                              ),
                              const SizedBox(height: 12),
                              Expanded(
                                child: _active == null
                                    ? const _IdleStage()
                                    : PlayerPanel(
                                        key: ValueKey(_active),
                                        player: _active!.player,
                                        clips: _active!.clips,
                                        mac: _active!.mac,
                                        hourDir: _active!.hourDir,
                                        hourStart: _active!.hourStart,
                                      ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    ),
  );
}

class _LibraryBackdrop extends StatelessWidget {
  const _LibraryBackdrop();

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Stack(
      children: [
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF0C1218), AppColors.bg],
              ),
            ),
          ),
        ),
        Positioned(
          top: -240,
          right: -120,
          child: Container(
            width: 520,
            height: 520,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  AppColors.mint.withValues(alpha: 0.06),
                  AppColors.mint.withValues(alpha: 0),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.date, required this.hourCount});

  final DateTime? date;
  final int hourCount;

  static const _weekdays = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];

  @override
  Widget build(BuildContext context) {
    final selected = date;
    return SizedBox(
      height: 26,
      child: Row(
        children: [
          if (selected == null)
            Text('还没有选择日期', style: Theme.of(context).textTheme.titleMedium)
          else ...[
            Text(
              '${selected.year}-${selected.month.toString().padLeft(2, '0')}-'
              '${selected.day.toString().padLeft(2, '0')}',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: AppColors.text,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              _weekdays[selected.weekday - 1],
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
          const Spacer(),
          if (hourCount > 0)
            _MetaPill(icon: Icons.schedule, label: '$hourCount 小时有录像'),
        ],
      ),
    );
  }
}

/// 一天 24 格的小时条：点哪一小时就从该整点开始播放。
class _HourStrip extends StatelessWidget {
  const _HourStrip({
    required this.hours,
    required this.selectedHour,
    required this.onPick,
  });

  final List<String> hours;
  final int? selectedHour;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final byHour = <int, String>{};
    for (final name in hours) {
      final start = parseHourDir(name);
      if (start == null) continue;
      byHour[cstTimeOfEpoch(start).hour] = name;
    }
    return Row(
      children: [
        for (var hour = 0; hour < 24; hour++) ...[
          if (hour > 0) const SizedBox(width: 4),
          Expanded(
            child: _HourCell(
              hour: hour,
              dir: byHour[hour],
              selected:
                  byHour[hour] != null &&
                  selectedHour != null &&
                  parseHourDir(byHour[hour]!) == selectedHour,
              onTap: byHour[hour] == null ? null : () => onPick(byHour[hour]!),
            ),
          ),
        ],
      ],
    );
  }
}

class _HourCell extends StatelessWidget {
  const _HourCell({
    required this.hour,
    required this.dir,
    required this.selected,
    required this.onTap,
  });

  final int hour;
  final String? dir;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final hasRecording = dir != null;
    final label = hour.toString().padLeft(2, '0');
    final foreground = selected
        ? const Color(0xFF04221C)
        : hasRecording
        ? AppColors.text
        : AppColors.faint;
    return Tooltip(
      message: hasRecording ? '$label:00 · 有录像' : '$label:00 · 无录像',
      waitDuration: const Duration(milliseconds: 420),
      child: Material(
        color: selected
            ? AppColors.mint
            : hasRecording
            ? Color.alphaBlend(
                AppColors.mint.withValues(alpha: 0.05),
                AppColors.panelAlt,
              )
            : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          hoverColor: AppColors.mint.withValues(alpha: 0.08),
          child: Container(
            height: 46,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: selected
                    ? AppColors.mint
                    : hasRecording
                    ? AppColors.mint.withValues(alpha: 0.24)
                    : AppColors.border.withValues(alpha: 0.35),
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    letterSpacing: 0.2,
                    color: foreground,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (hasRecording)
                  Positioned(
                    top: 5,
                    right: 5,
                    child: Container(
                      width: 4,
                      height: 4,
                      decoration: BoxDecoration(
                        color: selected
                            ? const Color(0xFF04221C)
                            : AppColors.mint,
                        shape: BoxShape.circle,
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
}

class _IdleStage extends StatelessWidget {
  const _IdleStage();

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: const Color(0xFF070B10),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.border),
    ),
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: AppColors.mintDeep,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.mint.withValues(alpha: 0.35)),
            ),
            child: const Icon(
              Icons.play_arrow_rounded,
              size: 28,
              color: AppColors.mint,
            ),
          ),
          const SizedBox(height: 16),
          Text('选一个小时开始回看', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 5),
          Text(
            '上方是这一天有录像的时段，点一下就从整点连续播放',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    ),
  );
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(
      color: AppColors.bgSoft,
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: AppColors.border),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: AppColors.faint),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(fontSize: 10.5, color: AppColors.muted),
        ),
      ],
    ),
  );
}

class _CalendarPanel extends StatelessWidget {
  const _CalendarPanel({
    required this.month,
    required this.selectedDate,
    required this.controller,
    required this.onPrevMonth,
    required this.onNextMonth,
    required this.onToday,
    required this.onSelectDate,
    required this.dayKey,
  });

  final DateTime month;
  final DateTime? selectedDate;
  final SessionController controller;
  final VoidCallback onPrevMonth;
  final VoidCallback onNextMonth;
  final VoidCallback onToday;
  final ValueChanged<DateTime> onSelectDate;
  final int Function(DateTime) dayKey;

  @override
  Widget build(BuildContext context) {
    final firstWeekday = DateTime(month.year, month.month).weekday - 1;
    final dayCount = DateTime(month.year, month.month + 1, 0).day;
    final (recordingDays, recordingHours) = _monthStats();
    return Container(
      decoration: BoxDecoration(
        color: AppColors.panel.withValues(alpha: 0.86),
        borderRadius: BorderRadius.circular(AppRadius.large),
        border: Border.all(color: AppColors.border),
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: Column(
        children: [
          Row(
            children: [
              _MonthButton(icon: Icons.chevron_left, onTap: onPrevMonth),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      '${month.year} 年 ${month.month} 月',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      '选择有录像的日期',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
              _MonthButton(icon: Icons.chevron_right, onTap: onNextMonth),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final day in ['一', '二', '三', '四', '五', '六', '日'])
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text(
                        day,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.faint,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.only(top: 2),
              physics: const ClampingScrollPhysics(),
              itemCount: firstWeekday + dayCount,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                childAspectRatio: 0.9,
                mainAxisSpacing: 3,
                crossAxisSpacing: 3,
              ),
              itemBuilder: (context, index) {
                if (index < firstWeekday) return const SizedBox.shrink();
                final number = index - firstWeekday + 1;
                final day = DateTime(month.year, month.month, number);
                final count = controller.hoursByDate[dayKey(day)]?.length ?? 0;
                final chosen =
                    selectedDate != null &&
                    dayKey(selectedDate!) == dayKey(day);
                final today = DateTime.now();
                final isToday = dayKey(today) == dayKey(day);
                return _DayCell(
                  number: number,
                  hours: count,
                  chosen: chosen,
                  isToday: isToday,
                  onTap: count == 0 ? null : () => onSelectDate(day),
                );
              },
            ),
          ),
          const Divider(height: 18),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.bgSoft,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _CalStat(label: '本月录像', value: '$recordingDays 天'),
                ),
                Container(width: 1, height: 24, color: AppColors.border),
                Expanded(
                  child: _CalStat(label: '累计时段', value: '$recordingHours 小时'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(
                Icons.folder_outlined,
                size: 15,
                color: AppColors.faint,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '录像根目录',
                      style: TextStyle(fontSize: 12, color: AppColors.text),
                    ),
                    Text(
                      controller.rootPath.isEmpty
                          ? '共享根目录'
                          : controller.rootPath,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: AppColors.faint,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: onToday,
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 30),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  textStyle: const TextStyle(
                    fontFamily: 'Microsoft YaHei UI',
                    fontSize: 11,
                  ),
                ),
                child: const Text('本月'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  (int, int) _monthStats() {
    var days = 0;
    var hours = 0;
    for (final entry in controller.hoursByDate.entries) {
      final year = entry.key ~/ 10000;
      final monthValue = entry.key ~/ 100 % 100;
      if (year != month.year || monthValue != month.month) continue;
      days++;
      hours += entry.value.length;
    }
    return (days, hours);
  }
}

class _CalStat extends StatelessWidget {
  const _CalStat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        value,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: AppColors.text,
        ),
      ),
      const SizedBox(height: 1),
      Text(label, style: const TextStyle(fontSize: 10, color: AppColors.faint)),
    ],
  );
}

class _MonthButton extends StatelessWidget {
  const _MonthButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.bgSoft,
    borderRadius: BorderRadius.circular(9),
    child: InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: onTap,
      child: SizedBox(
        width: 30,
        height: 30,
        child: Icon(icon, size: 18, color: AppColors.muted),
      ),
    ),
  );
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.number,
    required this.hours,
    required this.chosen,
    required this.isToday,
    required this.onTap,
  });

  final int number;
  final int hours;
  final bool chosen;
  final bool isToday;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = hours > 0;
    final background = chosen
        ? AppColors.mint
        : enabled
        ? AppColors.panelAlt
        : Colors.transparent;
    final border = chosen
        ? Border.all(color: AppColors.mint)
        : Border.all(color: enabled ? AppColors.border : Colors.transparent);
    return Tooltip(
      message: enabled ? '$hours 小时录像' : '无录像',
      waitDuration: const Duration(milliseconds: 450),
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(9),
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: onTap,
          hoverColor: AppColors.mint.withValues(alpha: 0.08),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(9),
              border: border,
            ),
            padding: const EdgeInsets.all(2),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '$number',
                    style: TextStyle(
                      height: 1.1,
                      fontSize: 13,
                      fontWeight: chosen ? FontWeight.w700 : FontWeight.w500,
                      color: chosen
                          ? const Color(0xFF04221C)
                          : enabled
                          ? AppColors.text
                          : AppColors.faint,
                    ),
                  ),
                  if (enabled) ...[
                    const SizedBox(height: 3),
                    Text(
                      '$hours 小时',
                      style: TextStyle(
                        height: 1.15,
                        fontSize: 8.5,
                        letterSpacing: 0.1,
                        color: chosen
                            ? const Color(0xFF04221C).withValues(alpha: 0.55)
                            : AppColors.faint,
                      ),
                    ),
                  ] else if (isToday)
                    Container(
                      width: 3,
                      height: 3,
                      margin: const EdgeInsets.only(top: 3),
                      decoration: const BoxDecoration(
                        color: AppColors.amber,
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DeviceSelector extends StatelessWidget {
  const _DeviceSelector({required this.controller, required this.onChanged});
  final SessionController controller;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final devices = controller.devices;
    if (devices.isEmpty) return const SizedBox.shrink();
    final current = controller.device ?? devices.first;
    return PopupMenuButton<String>(
      tooltip: '切换摄像头',
      initialValue: controller.device,
      position: PopupMenuPosition.under,
      color: AppColors.panelAlt,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.small),
        side: const BorderSide(color: AppColors.border),
      ),
      onSelected: (value) async {
        if (value == controller.device) return;
        try {
          await controller.selectDevice(value);
          controller.saveLastDevice(value);
          onChanged();
        } catch (e) {
          if (context.mounted) {
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text('切换摄像头失败：$e')));
          }
        }
      },
      itemBuilder: (context) => [
        for (final mac in devices)
          PopupMenuItem<String>(
            value: mac,
            height: 40,
            child: Row(
              children: [
                Icon(
                  mac == controller.device
                      ? Icons.check
                      : Icons.videocam_outlined,
                  size: 15,
                  color: mac == controller.device
                      ? AppColors.mint
                      : AppColors.muted,
                ),
                const SizedBox(width: 9),
                Text(
                  mac,
                  style: TextStyle(
                    fontSize: 12,
                    color: mac == controller.device
                        ? AppColors.text
                        : AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
      ],
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: AppColors.bgSoft,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppColors.borderStrong),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.videocam_outlined,
              size: 15,
              color: AppColors.mint,
            ),
            const SizedBox(width: 8),
            Text(
              current,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.text,
                letterSpacing: 0.4,
              ),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.expand_more, size: 16, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}

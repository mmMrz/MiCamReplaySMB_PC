import 'package:material_ui/material_ui.dart';

import '../app/session_controller.dart';
import '../domain/naming.dart';
import '../domain/time_axis.dart';
import 'player_page.dart';
import 'settings_page.dart';

class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key, required this.controller});
  final SessionController controller;

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  late DateTime _month;
  bool _openingHour = false;

  SessionController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    final date = _controller.selectedDate ?? DateTime.now();
    _month = DateTime(date.year, date.month);
  }

  int _key(DateTime date) => date.year * 10000 + date.month * 100 + date.day;

  Future<void> _openHour(String dir) async {
    if (_openingHour) return;
    _openingHour = true;
    try {
      await _controller.selectHour(dir);
      if (!mounted) return;
      if (_controller.clips.isEmpty) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('这一小时没有可播放的片段。')));
        return;
      }
      final start = parseHourDir(dir)!;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PlayerPage(
            player: _controller.createPlayerController(),
            clips: _controller.clips,
            mac: _controller.device!,
            hourDir: dir,
            hourStart: start,
          ),
        ),
      );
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

  void _jumpToLatest() {
    final date = _controller.selectedDate;
    if (date == null) return;
    setState(() => _month = DateTime(date.year, date.month));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('米家回看'),
      actions: [
        _DeviceSelector(
          controller: _controller,
          onChanged: () {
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
        IconButton(
          tooltip: '断开连接',
          onPressed: _disconnect,
          icon: const Icon(Icons.link_off),
        ),
        const SizedBox(width: 8),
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
        final firstWeekday = DateTime(_month.year, _month.month).weekday - 1;
        final dayCount = DateTime(_month.year, _month.month + 1, 0).day;
        return Column(
          children: [
            if (_controller.error != null)
              Material(
                color: Theme.of(context).colorScheme.errorContainer
                    .withValues(alpha: 0.4),
                child: ListTile(
                  dense: true,
                  leading: Icon(
                    Icons.error_outline,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  title: Text(_controller.error!),
                  trailing: IconButton(
                    tooltip: '关闭',
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: _controller.clearError,
                  ),
                ),
              ),
            Expanded(
              child: Row(
                children: [
                  SizedBox(
                    width: 340,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              IconButton(
                                tooltip: '上个月',
                                onPressed: () => setState(
                                  () => _month = DateTime(
                                    _month.year,
                                    _month.month - 1,
                                  ),
                                ),
                                icon: const Icon(Icons.chevron_left),
                              ),
                              Expanded(
                                child: Text(
                                  '${_month.year} 年 ${_month.month} 月',
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                              ),
                              IconButton(
                                tooltip: '下个月',
                                onPressed: () => setState(
                                  () => _month = DateTime(
                                    _month.year,
                                    _month.month + 1,
                                  ),
                                ),
                                icon: const Icon(Icons.chevron_right),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              for (final day in [
                                '一',
                                '二',
                                '三',
                                '四',
                                '五',
                                '六',
                                '日',
                              ])
                                Expanded(
                                  child: Center(
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 6,
                                      ),
                                      child: Text(
                                        day,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          Expanded(
                            child: GridView.builder(
                              padding: const EdgeInsets.only(top: 4),
                              physics: const ClampingScrollPhysics(),
                              itemCount: firstWeekday + dayCount,
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 7,
                                    childAspectRatio: 0.94,
                                    mainAxisSpacing: 2,
                                    crossAxisSpacing: 2,
                                  ),
                              itemBuilder: (context, index) {
                                if (index < firstWeekday) {
                                  return const SizedBox.shrink();
                                }
                                final number = index - firstWeekday + 1;
                                final day = DateTime(
                                  _month.year,
                                  _month.month,
                                  number,
                                );
                                final count =
                                    _controller
                                        .hoursByDate[_key(day)]
                                        ?.length ??
                                    0;
                                final chosen =
                                    date != null && _key(date) == _key(day);
                                final scheme = Theme.of(context).colorScheme;
                                return Material(
                                  color: chosen
                                      ? scheme.primaryContainer
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(8),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(8),
                                    onTap: count == 0
                                        ? null
                                        : () => _controller.selectDate(day),
                                    child: Padding(
                                      padding: const EdgeInsets.all(2),
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              '$number',
                                              style: TextStyle(
                                                height: 1.1,
                                                color: count == 0
                                                    ? Theme.of(context)
                                                          .disabledColor
                                                    : null,
                                              ),
                                            ),
                                            if (count > 0)
                                              Text(
                                                '$count 小时',
                                                maxLines: 1,
                                                overflow: TextOverflow.clip,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .labelSmall
                                                    ?.copyWith(height: 1.1),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          const Divider(height: 16),
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.folder_outlined),
                            title: const Text('录像根目录'),
                            subtitle: Text(
                              _controller.rootPath.isEmpty
                                  ? '共享根目录'
                                  : _controller.rootPath,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            date == null
                                ? '选择有录像的日期'
                                : '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')} · 选择小时',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _controller.devices.isEmpty
                                ? '这个目录下没有找到摄像头目录'
                                : '共 ${_controller.devices.length} 台摄像头 · 点格子从整点开始播放',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 18),
                          Expanded(
                            child: _HourGrid(
                              hours: hours,
                              selectedHour: _controller.selectedHour,
                              onPick: _openHour,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _DeviceSelector extends StatelessWidget {
  const _DeviceSelector({required this.controller, required this.onChanged});
  final SessionController controller;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final devices = controller.devices;
    if (devices.isEmpty) return const SizedBox.shrink();
    if (devices.length == 1) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(devices.first),
        ),
      );
    }
    return DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: controller.device,
        borderRadius: BorderRadius.circular(8),
        items: [
          for (final mac in devices)
            DropdownMenuItem(value: mac, child: Text(mac)),
        ],
        onChanged: (value) async {
          if (value == null) return;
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
      ),
    );
  }
}

class _HourGrid extends StatelessWidget {
  const _HourGrid({
    required this.hours,
    required this.selectedHour,
    required this.onPick,
  });

  final List<String> hours;
  final int? selectedHour;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    // 每小时目录只解析一次，避免在 24 个格子里反复跑正则。
    final byHour = <int, String>{};
    for (final name in hours) {
      final start = parseHourDir(name);
      if (start == null) continue;
      byHour[cstTimeOfEpoch(start).hour] = name;
    }
    final scheme = Theme.of(context).colorScheme;
    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        childAspectRatio: 2.4,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
      ),
      itemCount: 24,
      itemBuilder: (context, hour) {
        final dir = byHour[hour];
        final selected =
            dir != null &&
            selectedHour != null &&
            parseHourDir(dir) == selectedHour;
        final label = '${hour.toString().padLeft(2, '0')}:00';
        return selected
            ? FilledButton.tonal(
                onPressed: () => onPick(dir),
                child: _HourLabel(text: label, hasRecording: true),
              )
            : OutlinedButton(
                onPressed: dir == null ? null : () => onPick(dir),
                style: OutlinedButton.styleFrom(
                  side: dir == null
                      ? null
                      : BorderSide(color: scheme.primary.withValues(alpha: .5)),
                ),
                child: _HourLabel(text: label, hasRecording: dir != null),
              );
      },
    );
  }
}

class _HourLabel extends StatelessWidget {
  const _HourLabel({required this.text, required this.hasRecording});
  final String text;
  final bool hasRecording;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(text),
        if (hasRecording) ...[
          const SizedBox(width: 6),
          Icon(
            Icons.circle,
            size: 6,
            color: Theme.of(context).colorScheme.primary,
          ),
        ],
      ],
    ),
  );
}

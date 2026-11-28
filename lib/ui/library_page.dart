import 'package:material_ui/material_ui.dart';

import '../app/player_controller.dart';
import '../app/session_controller.dart';
import '../domain/naming.dart';
import 'app_theme.dart';
import 'player_panel.dart';
import 'settings_page.dart';
import 'widgets/device_selector.dart';
import 'widgets/hour_strip.dart';
import 'widgets/library_chrome.dart';
import 'widgets/month_calendar.dart';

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
  _ActiveHour? _active;

  /// 选择令牌：每次换日期/小时都自增，异步读盘结束后凭它丢弃过期结果，
  /// 避免快速切换时旧请求把播放器打开到上一个日期。
  int _selectionToken = 0;

  /// 最近一次请求的小时目录；加载进行中再点别的先记下来，等前一个结束后再加载。
  (int, String)? _pendingHour;
  bool _hourLoading = false;

  SessionController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    final date = _controller.selectedDate ?? DateTime.now();
    _month = DateTime(date.year, date.month);
  }

  int _key(DateTime date) => date.year * 10000 + date.month * 100 + date.day;

  /// 换日期/设备时先停掉当前播放：旧小时的片段列表已经不再对应当前选择。
  void _closePlayer() {
    if (_active == null) return;
    setState(() => _active = null);
  }

  void _syncMonth() {
    final date = _controller.selectedDate;
    if (date == null) return;
    final month = DateTime(date.year, date.month);
    if (month.year != _month.year || month.month != _month.month) {
      setState(() => _month = month);
    }
  }

  Future<void> _selectDate(DateTime day) => _openDay(day, last: false);

  /// 换日期后直接播当天一个时段（默认第一个；[last] 为 true 时取最后一个）。
  Future<void> _openDay(DateTime day, {required bool last}) async {
    final token = ++_selectionToken;
    _pendingHour = null;
    _closePlayer();
    await _controller.selectDate(day);
    if (!mounted || token != _selectionToken) return;
    _syncMonth();
    final hours = _controller.hoursFor(day);
    if (hours.isEmpty) return;
    await _selectHour(last ? hours.last : hours.first);
  }

  Future<void> _selectHour(String dir) async {
    final start = parseHourDir(dir);
    if (start == null) return;
    // 再点当前这一小时视为“从头重播”，避免看起来点了没反应。
    final active = _active;
    if (active != null && active.hourStart == start) {
      _cancelSelection();
      await active.player.jumpToHourStart(autoplay: true);
      return;
    }
    _pendingHour = (++_selectionToken, dir);
    if (_hourLoading) return;
    _hourLoading = true;
    try {
      while (_pendingHour != null) {
        final (token, pendingDir) = _pendingHour!;
        _pendingHour = null;
        await _loadHour(pendingDir, token);
      }
    } finally {
      _hourLoading = false;
    }
  }

  /// 真正读盘并创建播放器；[token] 已过期说明用户又选了别的日期/小时，
  /// 结果直接丢弃，不打开旧日期的播放器。
  Future<void> _loadHour(String dir, int token) async {
    final start = parseHourDir(dir);
    if (start == null) return;
    try {
      await _controller.selectHour(dir);
      if (!mounted || token != _selectionToken) return;
      final clips = _controller.clips;
      if (clips.isEmpty) {
        _toast('这一小时没有可播放的片段。');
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
      if (mounted && token == _selectionToken) _toast(e.message);
    } catch (e) {
      if (mounted && token == _selectionToken) _toast('打开这一小时失败：$e');
    }
  }

  /// 刷新/切换设备时放弃尚未完成的小时加载。
  void _cancelSelection() {
    _selectionToken++;
    _pendingHour = null;
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _refresh() async {
    _cancelSelection();
    _closePlayer();
    try {
      await _controller.loadDevices(preferredDevice: _controller.device);
      if (!mounted) return;
      _syncMonth();
    } catch (e) {
      if (!mounted) return;
      _toast('刷新失败：$e');
    }
  }

  Future<void> _disconnect() async {
    await _controller.disconnect();
    if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
  }

  /// 跳到最近一天并直接播当天最后一小时；没有录像时给明确提示，
  /// 避免按钮看起来“点了没反应”。
  Future<void> _jumpToLatest() async {
    final keys = _controller.hoursByDate.keys;
    if (keys.isEmpty) {
      _toast('这台摄像头还没有录像。');
      return;
    }
    final latest = keys.reduce((a, b) => a > b ? a : b);
    final date = DateTime(latest ~/ 10000, latest ~/ 100 % 100, latest % 100);
    await _openDay(date, last: true);
  }

  Future<void> _switchDevice(String mac) async {
    try {
      _cancelSelection();
      _closePlayer();
      await _controller.selectDevice(mac);
      _controller.saveLastDevice(mac);
      if (mounted) _syncMonth();
    } catch (e) {
      if (mounted) _toast('切换摄像头失败：$e');
    }
  }

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsPage(controller: _controller),
      ),
    );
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
        DeviceSelector(
          devices: _controller.devices,
          current: _controller.device,
          onSelected: _switchDevice,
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
          onPressed: _openSettings,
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
            const Positioned.fill(child: LibraryBackdrop()),
            Column(
              children: [
                if (_controller.error != null)
                  _ErrorBanner(
                    message: _controller.error!,
                    onClose: _controller.clearError,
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
                          child: MonthCalendarPanel(
                            month: _month,
                            selectedDate: date,
                            hoursByDate: _controller.hoursByDate,
                            dayKey: _key,
                            rootPath: _controller.rootPath,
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
                          ),
                        ),
                        const SizedBox(width: 18),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              LibraryDayHeader(
                                date: date,
                                hourCount: hours.length,
                              ),
                              const SizedBox(height: 10),
                              HourStrip(
                                hours: hours,
                                selectedHour: _controller.selectedHour,
                                onPick: _selectHour,
                              ),
                              const SizedBox(height: 12),
                              Expanded(
                                child: _active == null
                                    ? IdleStage(
                                        noDevice: _controller.devices.isEmpty,
                                      )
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

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, required this.onClose});
  final String message;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(20, 8, 12, 8),
    decoration: BoxDecoration(
      color: AppColors.danger.withValues(alpha: 0.08),
      border: const Border(bottom: BorderSide(color: AppColors.border)),
    ),
    child: Row(
      children: [
        const Icon(Icons.error_outline, size: 17, color: AppColors.danger),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            message,
            style: const TextStyle(color: AppColors.danger, fontSize: 12),
          ),
        ),
        IconButton(
          tooltip: '关闭',
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.close, size: 16),
          onPressed: onClose,
        ),
      ],
    ),
  );
}

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../app/player_controller.dart';
import '../app/session_controller.dart';
import '../native/window_ffi.dart';
import 'widgets/player_controls.dart';
import 'widgets/player_stage.dart';

/// 主界面右侧的内嵌播放台：舞台 + 控制条，并接管播放快捷键。
///
/// 每次切换小时都由上层新建一个 [PlayerController] 并换掉本组件的 key，
/// 旧实例在 [dispose] 里统一停机，避免两小时同时占用带宽。
class PlayerPanel extends StatefulWidget {
  const PlayerPanel({
    super.key,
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

  @override
  State<PlayerPanel> createState() => _PlayerPanelState();
}

class _PlayerPanelState extends State<PlayerPanel> {
  late final PlayerController _player;
  double? _trackPreview;
  bool _maximized = false;

  /// 拖动进度条时的实时定位：节流 250ms，只追最新目标。
  Timer? _scrubTimer;
  int? _scrubTarget;
  bool? _resumeAfterScrub;

  /// 拖动预览期间为 true，用于隐藏画面中央的播放键。
  bool _scrubbing = false;

  @override
  void initState() {
    super.initState();
    _player = widget.player;
    _player.listen();
    ServicesBinding.instance.keyboard.addHandler(_handleKey);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _player.start(
        clips: widget.clips,
        mac: widget.mac,
        hourDir: widget.hourDir,
        hourStart: widget.hourStart,
      );
    });
  }

  @override
  void dispose() {
    ServicesBinding.instance.keyboard.removeHandler(_handleKey);
    _scrubTimer?.cancel();
    _player.dispose();
    super.dispose();
  }

  double get _seconds => _trackPreview ?? _player.timelineSeconds;

  void _startScrub(double seconds) {
    _scrubbing = true;
    _resumeAfterScrub = _player.isPlaying;
    if (_player.isPlaying) _player.togglePlayback();
    _previewScrub(seconds);
  }

  void _previewScrub(double seconds) {
    setState(() => _trackPreview = seconds);
    _scrubTarget = widget.hourStart + seconds.floor();
    _scrubTimer ??= Timer(const Duration(milliseconds: 250), () {
      _scrubTimer = null;
      final target = _scrubTarget;
      _scrubTarget = null;
      if (!mounted || target == null) return;
      // 拖动中保持暂停，只在目标位置取画面，松手后再按原状态恢复。
      unawaited(_player.seekTo(target, autoplay: false));
    });
  }

  Future<void> _finishScrub(int epoch) async {
    _scrubTimer?.cancel();
    _scrubTimer = null;
    _scrubTarget = null;
    final resume = _resumeAfterScrub ?? _player.isPlaying;
    _resumeAfterScrub = null;
    await _player.seekTo(epoch, autoplay: resume);
    if (!mounted) return;
    setState(() {
      _trackPreview = null;
      _scrubbing = false;
    });
  }

  bool _handleKey(KeyEvent event) {
    if (event is! KeyDownEvent) return false;
    // 设置页/对话框盖在本页之上时不再抢键盘，避免打字或按空格误触发播放。
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return false;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.space) {
      if (_player.error != null && !_player.busy) {
        _player.retry();
      } else {
        _player.togglePlayback();
      }
    } else if (key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.keyJ) {
      _player.seekRelative(-10);
    } else if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.keyL) {
      _player.seekRelative(10);
    } else if (key == LogicalKeyboardKey.arrowUp) {
      _player.volumeUp();
    } else if (key == LogicalKeyboardKey.arrowDown) {
      _player.volumeDown();
    } else if (key == LogicalKeyboardKey.home) {
      _player.jumpToHourStart();
    } else if (key == LogicalKeyboardKey.keyF) {
      setState(() => _maximized = WindowFfi.instance.toggleMaximize());
    } else if (key == LogicalKeyboardKey.escape) {
      if (!_maximized) return false;
      WindowFfi.instance.restore();
      setState(() => _maximized = false);
    } else {
      return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _player,
    builder: (context, _) => Column(
      children: [
        Expanded(
          child: PlayerStage(player: _player, scrubbing: _scrubbing),
        ),
        const SizedBox(height: 12),
        PlayerControls(
          player: _player,
          clips: widget.clips,
          hourStart: widget.hourStart,
          seconds: _seconds,
          maximized: _maximized,
          onToggleMaximize: () =>
              setState(() => _maximized = WindowFfi.instance.toggleMaximize()),
          onScrubStart: _startScrub,
          onPreview: _previewScrub,
          onSeek: _finishScrub,
        ),
      ],
    ),
  );
}

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../app/player_controller.dart';
import '../app/session_controller.dart';
import '../domain/format.dart';
import '../domain/time_axis.dart';
import '../native/window_ffi.dart';
import 'app_theme.dart';
import 'hour_track.dart';

/// 主界面右侧的内嵌播放台：舞台 + 轨道 + 控制条。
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
    _player.dispose();
    super.dispose();
  }

  double get _seconds => _trackPreview ?? _player.timelineSeconds;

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
      if (_maximized) {
        WindowFfi.instance.restore();
        setState(() => _maximized = false);
      } else {
        return false;
      }
    } else {
      return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final totalBytes = widget.clips.fold<int>(
      0,
      (sum, clip) => sum + clip.size,
    );
    return AnimatedBuilder(
      animation: _player,
      builder: (context, _) => Column(
        children: [
          Expanded(
            child: MouseRegion(
              cursor: _player.canInteract
                  ? SystemMouseCursors.click
                  : MouseCursor.defer,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _player.canInteract ? _player.togglePlayback : null,
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: const Color(0xFF05070A),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.borderStrong),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x66000000),
                        blurRadius: 30,
                        offset: Offset(0, 14),
                      ),
                    ],
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Center(
                        child: AspectRatio(
                          aspectRatio: 16 / 9,
                          child: _player.surface.buildSurface(),
                        ),
                      ),
                      if (_player.notice != null)
                        Positioned(
                          top: 14,
                          left: 0,
                          right: 0,
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.panel.withValues(alpha: 0.92),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: AppColors.borderStrong,
                                ),
                              ),
                              child: Text(
                                _player.notice!,
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: AppColors.panel,
              borderRadius: BorderRadius.circular(AppRadius.large),
              border: Border.all(color: AppColors.border),
            ),
            padding: const EdgeInsets.fromLTRB(16, 8, 10, 12),
            child: Column(
              children: [
                Row(
                  children: [
                    Text(
                      '${clockInHour(widget.hourStart, 0)} 这一小时',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        '${widget.clips.length} 段'
                        '${totalBytes > 0 ? ' · 共 ${formatSumSize(totalBytes)}' : ''}',
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: _maximized ? '退出全屏（Esc）' : '全屏（F）',
                      visualDensity: VisualDensity.compact,
                      iconSize: 19,
                      onPressed: () => setState(
                        () => _maximized = WindowFfi.instance.toggleMaximize(),
                      ),
                      icon: Icon(
                        _maximized ? Icons.fullscreen_exit : Icons.fullscreen,
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    SizedBox(
                      width: 58,
                      child: Text(
                        clockInHour(widget.hourStart, _seconds),
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.text,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    Expanded(
                      child: SizedBox(
                        height: 44,
                        child: AbsorbPointer(
                          absorbing: !_player.canInteract,
                          child: HourTrack(
                            clips: _player.clips,
                            hourStart: widget.hourStart,
                            position: _seconds,
                            cached: _player.cachedStatus,
                            onPreview: (seconds) =>
                                setState(() => _trackPreview = seconds),
                            onSeek: (epoch) {
                              setState(() => _trackPreview = null);
                              _player.seekTo(epoch);
                            },
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 58,
                      child: Text(
                        clockInHour(widget.hourStart, 3599),
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.faint,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    _PlayButton(
                      playing: _player.isPlaying,
                      onTap: _player.togglePlayback,
                    ),
                    const SizedBox(width: 14),
                    _Chip(icon: Icons.segment, label: _player.segmentLabel),
                    const SizedBox(width: 8),
                    if (_player.isWorking) ...[
                      const SizedBox(
                        width: 13,
                        height: 13,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 7),
                    ],
                    Flexible(
                      child: Text(
                        _player.downloadLabel,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    const Spacer(),
                    _Chip(
                      icon: _player.volume == 0
                          ? Icons.volume_off_outlined
                          : Icons.volume_up_outlined,
                      label: '${_player.volume.round()}%',
                    ),
                  ],
                ),
                if (_player.error != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
                    decoration: BoxDecoration(
                      color: AppColors.danger.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(AppRadius.small),
                      border: Border.all(
                        color: AppColors.danger.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.error_outline,
                          size: 16,
                          color: AppColors.danger,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _player.error!,
                            style: const TextStyle(
                              color: AppColors.danger,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: _player.retry,
                          child: const Text('重试'),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.playing, required this.onTap});
  final bool playing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: playing ? '暂停（空格）' : '播放（空格）',
    child: Material(
      color: AppColors.mint,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(
            playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
            size: 26,
            color: const Color(0xFF04221C),
          ),
        ),
      ),
    ),
  );
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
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
          style: const TextStyle(fontSize: 11, color: AppColors.muted),
        ),
      ],
    ),
  );
}

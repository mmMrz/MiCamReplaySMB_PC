import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/player_controller.dart';
import '../app_theme.dart';

/// 播放舞台：2K 画面按 16:9 居中，叠加缺片提示、暂停按钮与加载指示。
class PlayerStage extends StatefulWidget {
  const PlayerStage({super.key, required this.player, this.scrubbing = false});

  final PlayerController player;

  /// 拖动进度条预览期间为 true：此时隐藏中央播放键，避免挡住画面。
  final bool scrubbing;

  @override
  State<PlayerStage> createState() => _PlayerStageState();
}

class _PlayerStageState extends State<PlayerStage> {
  late final PlayerController _player;
  late final Widget _surface;

  /// 加载/跨片定位超过 300ms 才显示角落的小转圈，避免缓存命中时闪一下。
  /// 只用一个不遮挡画面的小指示器，不要整屏遮黑：换段时旧画面继续可见，
  /// 直到新片段真正出帧。
  Timer? _bufferTimer;
  bool _showBuffer = false;

  @override
  void initState() {
    super.initState();
    _player = widget.player;
    // 只在初始化时构建一次画面组件，避免每次状态刷新都重建 Video 表面。
    _surface = _player.surface.buildSurface();
    _player.addListener(_handlePlayerState);
  }

  @override
  void dispose() {
    _player.removeListener(_handlePlayerState);
    _bufferTimer?.cancel();
    super.dispose();
  }

  void _handlePlayerState() {
    final working = _player.isWorking && _player.error == null;
    if (working) {
      _bufferTimer ??= Timer(const Duration(milliseconds: 300), () {
        _bufferTimer = null;
        if (!mounted) return;
        if (_player.isWorking && _player.error == null) {
          setState(() => _showBuffer = true);
        }
      });
      return;
    }
    _bufferTimer?.cancel();
    _bufferTimer = null;
    if (_showBuffer) setState(() => _showBuffer = false);
  }

  @override
  Widget build(BuildContext context) {
    final canInteract = _player.canInteract;
    final paused =
        canInteract &&
        !_player.isPlaying &&
        !_player.isWorking &&
        _player.error == null;
    return MouseRegion(
      cursor: canInteract ? SystemMouseCursors.click : MouseCursor.defer,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: canInteract ? _player.togglePlayback : null,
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
                child: AspectRatio(aspectRatio: 16 / 9, child: _surface),
              ),
              IgnorePointer(
                child: AnimatedOpacity(
                  opacity: _showBuffer && _player.error == null ? 1 : 0,
                  duration: const Duration(milliseconds: 140),
                  child: Align(
                    alignment: Alignment.topRight,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Container(
                        width: 30,
                        height: 30,
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: AppColors.panel.withValues(alpha: 0.82),
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.borderStrong),
                        ),
                        child: const CircularProgressIndicator(
                          strokeWidth: 2.2,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              _CenterPlayOverlay(
                visible: paused && !widget.scrubbing,
                finished: _player.finished,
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
                        border: Border.all(color: AppColors.borderStrong),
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
    );
  }
}

/// 暂停时画面中央的半透明播放/重播按钮；点击穿透到舞台的单击暂停/继续。
class _CenterPlayOverlay extends StatelessWidget {
  const _CenterPlayOverlay({required this.visible, required this.finished});
  final bool visible;
  final bool finished;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedOpacity(
      opacity: visible ? 1 : 0,
      duration: const Duration(milliseconds: 160),
      child: Center(
        child: Container(
          width: 78,
          height: 78,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.46),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
            boxShadow: const [
              BoxShadow(color: Color(0x66000000), blurRadius: 24),
            ],
          ),
          child: Icon(
            finished ? Icons.replay_rounded : Icons.play_arrow_rounded,
            size: 42,
            color: AppColors.mint,
          ),
        ),
      ),
    ),
  );
}

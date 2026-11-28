import 'package:material_ui/material_ui.dart';

import '../../app/player_controller.dart';
import '../app_theme.dart';

/// 播放舞台：2K 画面按 16:9 居中，顶部叠加“缺片提示”。
class PlayerStage extends StatelessWidget {
  const PlayerStage({super.key, required this.player});

  final PlayerController player;

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: player.canInteract ? SystemMouseCursors.click : MouseCursor.defer,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: player.canInteract ? player.togglePlayback : null,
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
                child: player.surface.buildSurface(),
              ),
            ),
            if (player.notice != null)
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
                      player.notice!,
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

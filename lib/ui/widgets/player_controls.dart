import 'package:material_ui/material_ui.dart';

import '../../app/player_controller.dart';
import '../../app/session_controller.dart';
import '../../domain/format.dart';
import '../../domain/time_axis.dart';
import '../app_theme.dart';
import '../hour_track.dart';

/// 播放控制条：小时标题、时间轴、播放/段位/缓存状态、音量与错误条。
class PlayerControls extends StatelessWidget {
  const PlayerControls({
    super.key,
    required this.player,
    required this.clips,
    required this.hourStart,
    required this.seconds,
    required this.maximized,
    required this.onToggleMaximize,
    required this.onScrubStart,
    required this.onPreview,
    required this.onSeek,
  });

  final PlayerController player;
  final List<ClipRecord> clips;
  final int hourStart;

  /// 当前显示位置（秒）；拖动预览时由外层传入预览值。
  final double seconds;
  final bool maximized;
  final VoidCallback onToggleMaximize;
  final ValueChanged<double> onScrubStart;
  final ValueChanged<double> onPreview;
  final ValueChanged<int> onSeek;

  @override
  Widget build(BuildContext context) {
    final totalBytes = clips.fold<int>(0, (sum, clip) => sum + clip.size);
    return Container(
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
                '${clockInHour(hourStart, 0)} 这一小时',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  '${clips.length} 段'
                  '${totalBytes > 0 ? ' · 共 ${formatSumSize(totalBytes)}' : ''}',
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: maximized ? '退出全屏（Esc）' : '全屏（F）',
                visualDensity: VisualDensity.compact,
                iconSize: 19,
                onPressed: onToggleMaximize,
                icon: Icon(
                  maximized ? Icons.fullscreen_exit : Icons.fullscreen,
                ),
              ),
            ],
          ),
          Row(
            children: [
              SizedBox(
                width: 58,
                child: Text(
                  clockInHour(hourStart, seconds),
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
                    absorbing: !player.canInteract,
                    child: HourTrack(
                      clips: player.clips,
                      hourStart: hourStart,
                      position: seconds,
                      cached: player.cachedStatus,
                      onScrubStart: onScrubStart,
                      onPreview: onPreview,
                      onSeek: onSeek,
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: 58,
                child: Text(
                  clockInHour(hourStart, 3599),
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
                playing: player.isPlaying,
                onTap: player.togglePlayback,
              ),
              const SizedBox(width: 14),
              _Chip(icon: Icons.segment, label: player.segmentLabel),
              const SizedBox(width: 8),
              if (player.isWorking) ...[
                const SizedBox(
                  width: 13,
                  height: 13,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 7),
              ],
              Flexible(
                child: Text(
                  player.downloadLabel,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              const Spacer(),
              _Chip(
                icon: player.volume == 0
                    ? Icons.volume_off_outlined
                    : Icons.volume_up_outlined,
                label: '${player.volume.round()}%',
              ),
            ],
          ),
          if (player.error != null) ...[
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
                      player.error!,
                      style: const TextStyle(
                        color: AppColors.danger,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  TextButton(onPressed: player.retry, child: const Text('重试')),
                ],
              ),
            ),
          ],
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

import 'package:material_ui/material_ui.dart';

import '../app_theme.dart';

/// 主界面背景：暗底渐变 + 右上角一层极淡的薄荷光晕。
class LibraryBackdrop extends StatelessWidget {
  const LibraryBackdrop({super.key});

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

/// 选中日期标题行：日期 + 星期 + 当天有录像的小时数。
class LibraryDayHeader extends StatelessWidget {
  const LibraryDayHeader({
    super.key,
    required this.date,
    required this.hourCount,
  });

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

/// 未选择小时时右侧的引导空态；没有摄像头目录时换成明确的排查提示。
class IdleStage extends StatelessWidget {
  const IdleStage({super.key, required this.noDevice});

  final bool noDevice;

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
            child: Icon(
              noDevice ? Icons.videocam_off_outlined : Icons.play_arrow_rounded,
              size: 28,
              color: AppColors.mint,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            noDevice ? '这个目录下没有找到摄像头' : '选一个小时开始回看',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 5),
          Text(
            noDevice
                ? '摄像头目录按 12 位十六进制 MAC 命名，请确认录像根目录选对了。'
                : '上方是这一天有录像的时段，点一下就从整点连续播放',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    ),
  );
}

/// 顶栏下方的错误条：会话/刷新失败时展示，可手动关闭。
class LibraryErrorBanner extends StatelessWidget {
  const LibraryErrorBanner({
    super.key,
    required this.message,
    required this.onClose,
  });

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

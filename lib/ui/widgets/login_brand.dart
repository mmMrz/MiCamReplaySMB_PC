import 'package:material_ui/material_ui.dart';

import '../app_theme.dart';

/// 登录页背景：左上薄荷与右下琥珀两团极淡的光晕。
class LoginBackdrop extends StatelessWidget {
  const LoginBackdrop({super.key});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF0E1A20), AppColors.bg, Color(0xFF080B0F)],
        stops: [0, 0.55, 1],
      ),
    ),
    child: Stack(
      children: [
        Positioned(
          top: -180,
          left: -140,
          child: _Glow(color: AppColors.mint, size: 460),
        ),
        Positioned(
          bottom: -220,
          right: -120,
          child: _Glow(color: AppColors.amber, size: 420),
        ),
      ],
    ),
  );
}

class _Glow extends StatelessWidget {
  const _Glow({required this.color, required this.size});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color.withValues(alpha: 0.10), color.withValues(alpha: 0)],
        ),
      ),
    ),
  );
}

/// 品牌区：宽屏时是左侧大标题 + 三条能力说明，窄屏时压成一行。
class LoginBrandPanel extends StatelessWidget {
  const LoginBrandPanel({super.key, required this.compact});
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '米家回看',
          style: Theme.of(context).textTheme.headlineMedium
              ?.copyWith(fontSize: compact ? 24 : 30),
        ),
        const SizedBox(height: 3),
        const Text(
          'MiCamReplay PC',
          style: TextStyle(
            fontSize: 11,
            letterSpacing: 2.4,
            color: AppColors.faint,
          ),
        ),
      ],
    );
    final badge = Container(
      width: compact ? 38 : 44,
      height: compact ? 38 : 44,
      decoration: BoxDecoration(
        color: AppColors.mintDeep,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppColors.mint.withValues(alpha: 0.35)),
      ),
      child: Icon(
        Icons.videocam_outlined,
        size: compact ? 20 : 24,
        color: AppColors.mint,
      ),
    );

    if (compact) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [badge, const SizedBox(width: 12), title],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(children: [badge, const SizedBox(width: 14), title]),
        const SizedBox(height: 44),
        Text(
          'NAS 里的每一小时，\n点开就能连着看。',
          style: Theme.of(context).textTheme.headlineLarge
              ?.copyWith(fontSize: 38, height: 1.28),
        ),
        const SizedBox(height: 18),
        const SizedBox(
          width: 420,
          child: Text(
            '不走米家 App，不经过云端。直接读取摄像头写入 NAS 的原始片段，'
            '按日期和小时定位，本地缓存让回看不再重复下载。',
            style: TextStyle(
              fontSize: 13.5,
              height: 1.75,
              color: AppColors.muted,
            ),
          ),
        ),
        const SizedBox(height: 36),
        const _Feature(
          icon: Icons.lan_outlined,
          title: 'SMB 直连',
          detail: '不需要映射网络盘符',
        ),
        const SizedBox(height: 16),
        const _Feature(
          icon: Icons.play_circle_outline,
          title: '整小时连续播放',
          detail: '跨片段无缝衔接，拖动即定位',
        ),
        const SizedBox(height: 16),
        const _Feature(
          icon: Icons.offline_pin_outlined,
          title: '本地缓存',
          detail: '看过的片段不再重复下载',
        ),
        const SizedBox(height: 40),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: AppColors.panel.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: AppColors.border),
          ),
          child: const Text(
            'SMB  ·  HEVC  ·  2K  ·  仅本机',
            style: TextStyle(
              fontSize: 10.5,
              letterSpacing: 1.2,
              color: AppColors.faint,
            ),
          ),
        ),
      ],
    );
  }
}

class _Feature extends StatelessWidget {
  const _Feature({
    required this.icon,
    required this.title,
    required this.detail,
  });
  final IconData icon;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: AppColors.panel,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.border),
        ),
        child: Icon(icon, size: 17, color: AppColors.mint),
      ),
      const SizedBox(width: 12),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: AppColors.text,
            ),
          ),
          const SizedBox(height: 1),
          Text(detail, style: Theme.of(context).textTheme.labelSmall),
        ],
      ),
    ],
  );
}

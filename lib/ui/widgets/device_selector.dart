import 'package:material_ui/material_ui.dart';

import '../app_theme.dart';

/// 顶栏摄像头切换：只有一台时退化成一个胶囊，多于一台才出现下拉。
class DeviceSelector extends StatelessWidget {
  const DeviceSelector({
    super.key,
    required this.devices,
    required this.current,
    required this.onSelected,
  });

  final List<String> devices;
  final String? current;
  final Future<void> Function(String value) onSelected;

  @override
  Widget build(BuildContext context) {
    if (devices.isEmpty) return const SizedBox.shrink();
    final selected = current ?? devices.first;
    return PopupMenuButton<String>(
      tooltip: '切换摄像头',
      initialValue: current,
      position: PopupMenuPosition.under,
      color: AppColors.panelAlt,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.small),
        side: const BorderSide(color: AppColors.border),
      ),
      onSelected: (value) {
        if (value == current) return;
        onSelected(value);
      },
      itemBuilder: (context) => [
        for (final mac in devices)
          PopupMenuItem<String>(
            value: mac,
            height: 40,
            child: Row(
              children: [
                Icon(
                  mac == current ? Icons.check : Icons.videocam_outlined,
                  size: 15,
                  color: mac == current ? AppColors.mint : AppColors.muted,
                ),
                const SizedBox(width: 9),
                Text(
                  mac,
                  style: TextStyle(
                    fontSize: 12,
                    color: mac == current ? AppColors.text : AppColors.muted,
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
              selected,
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

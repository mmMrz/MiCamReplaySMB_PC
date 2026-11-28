import 'package:material_ui/material_ui.dart';

import '../../domain/naming.dart';
import '../../domain/time_axis.dart';
import '../app_theme.dart';

/// 一天 24 格的小时条：点哪一小时就从该整点开始播放。
class HourStrip extends StatelessWidget {
  const HourStrip({
    super.key,
    required this.hours,
    required this.selectedHour,
    required this.onPick,
  });

  final List<String> hours;

  /// 当前播放小时的起点 epoch；null 表示没有正在播放的小时。
  final int? selectedHour;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final byHour = <int, String>{};
    for (final name in hours) {
      final start = parseHourDir(name);
      if (start == null) continue;
      byHour[cstTimeOfEpoch(start).hour] = name;
    }
    return Row(
      children: [
        for (var hour = 0; hour < 24; hour++) ...[
          if (hour > 0) const SizedBox(width: 4),
          Expanded(
            child: _HourCell(
              hour: hour,
              dir: byHour[hour],
              selected:
                  byHour[hour] != null &&
                  selectedHour != null &&
                  parseHourDir(byHour[hour]!) == selectedHour,
              onTap: byHour[hour] == null ? null : () => onPick(byHour[hour]!),
            ),
          ),
        ],
      ],
    );
  }
}

class _HourCell extends StatelessWidget {
  const _HourCell({
    required this.hour,
    required this.dir,
    required this.selected,
    required this.onTap,
  });

  final int hour;
  final String? dir;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final hasRecording = dir != null;
    final label = hour.toString().padLeft(2, '0');
    final foreground = selected
        ? const Color(0xFF04221C)
        : hasRecording
        ? AppColors.text
        : AppColors.faint;
    return Tooltip(
      message: hasRecording ? '$label:00 · 有录像' : '$label:00 · 无录像',
      waitDuration: const Duration(milliseconds: 420),
      child: Material(
        color: selected
            ? AppColors.mint
            : hasRecording
            ? Color.alphaBlend(
                AppColors.mint.withValues(alpha: 0.05),
                AppColors.panelAlt,
              )
            : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          hoverColor: AppColors.mint.withValues(alpha: 0.08),
          child: Container(
            height: 46,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: selected
                    ? AppColors.mint
                    : hasRecording
                    ? AppColors.mint.withValues(alpha: 0.24)
                    : AppColors.border.withValues(alpha: 0.35),
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    letterSpacing: 0.2,
                    color: foreground,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (hasRecording)
                  Positioned(
                    top: 5,
                    right: 5,
                    child: Container(
                      width: 4,
                      height: 4,
                      decoration: BoxDecoration(
                        color: selected
                            ? const Color(0xFF04221C)
                            : AppColors.mint,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

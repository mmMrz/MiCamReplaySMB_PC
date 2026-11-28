import 'package:material_ui/material_ui.dart';

import '../../domain/time_axis.dart';
import '../app_theme.dart';

/// 左栏月历：只有存在录像的日期可点，格子下行是当天真实小时数（不封顶）。
class MonthCalendarPanel extends StatelessWidget {
  const MonthCalendarPanel({
    super.key,
    required this.month,
    required this.selectedDate,
    required this.hoursByDate,
    required this.dayKey,
    required this.onPrevMonth,
    required this.onNextMonth,
    required this.onToday,
    required this.onSelectDate,
    required this.rootPath,
  });

  final DateTime month;
  final DateTime? selectedDate;

  /// 日期键（YYYYMMDD 整数）→ 该日的小时目录名。
  final Map<int, List<String>> hoursByDate;
  final int Function(DateTime) dayKey;
  final VoidCallback onPrevMonth;
  final VoidCallback onNextMonth;
  final VoidCallback onToday;
  final ValueChanged<DateTime> onSelectDate;
  final String rootPath;

  @override
  Widget build(BuildContext context) {
    final firstWeekday = DateTime(month.year, month.month).weekday - 1;
    final dayCount = DateTime(month.year, month.month + 1, 0).day;
    // “今天”按录像使用的 UTC+8 口径，和日期键保持一致。
    final todayKey = dayKey(
      cstTimeOfEpoch(DateTime.now().millisecondsSinceEpoch ~/ 1000),
    );
    final (recordingDays, recordingHours) = _monthStats();
    return Container(
      decoration: BoxDecoration(
        color: AppColors.panel.withValues(alpha: 0.86),
        borderRadius: BorderRadius.circular(AppRadius.large),
        border: Border.all(color: AppColors.border),
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: Column(
        children: [
          Row(
            children: [
              _MonthButton(icon: Icons.chevron_left, onTap: onPrevMonth),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      '${month.year} 年 ${month.month} 月',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      '选择有录像的日期',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
              _MonthButton(icon: Icons.chevron_right, onTap: onNextMonth),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final day in ['一', '二', '三', '四', '五', '六', '日'])
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text(
                        day,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.faint,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.only(top: 2),
              physics: const ClampingScrollPhysics(),
              itemCount: firstWeekday + dayCount,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                childAspectRatio: 0.9,
                mainAxisSpacing: 3,
                crossAxisSpacing: 3,
              ),
              itemBuilder: (context, index) {
                if (index < firstWeekday) return const SizedBox.shrink();
                final number = index - firstWeekday + 1;
                final day = DateTime(month.year, month.month, number);
                final count = hoursByDate[dayKey(day)]?.length ?? 0;
                final chosen =
                    selectedDate != null &&
                    dayKey(selectedDate!) == dayKey(day);
                final isToday = todayKey == dayKey(day);
                return _DayCell(
                  number: number,
                  hours: count,
                  chosen: chosen,
                  isToday: isToday,
                  onTap: count == 0 ? null : () => onSelectDate(day),
                );
              },
            ),
          ),
          const Divider(height: 18),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.bgSoft,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _CalStat(label: '本月录像', value: '$recordingDays 天'),
                ),
                Container(width: 1, height: 24, color: AppColors.border),
                Expanded(
                  child: _CalStat(label: '累计时段', value: '$recordingHours 小时'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(
                Icons.folder_outlined,
                size: 15,
                color: AppColors.faint,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '录像根目录',
                      style: TextStyle(fontSize: 12, color: AppColors.text),
                    ),
                    Text(
                      rootPath.isEmpty ? '共享根目录' : rootPath,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: AppColors.faint,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: onToday,
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 30),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  textStyle: const TextStyle(
                    fontFamily: 'Microsoft YaHei UI',
                    fontSize: 11,
                  ),
                ),
                child: const Text('本月'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  (int, int) _monthStats() {
    var days = 0;
    var hours = 0;
    for (final entry in hoursByDate.entries) {
      final year = entry.key ~/ 10000;
      final monthValue = entry.key ~/ 100 % 100;
      if (year != month.year || monthValue != month.month) continue;
      days++;
      hours += entry.value.length;
    }
    return (days, hours);
  }
}

class _CalStat extends StatelessWidget {
  const _CalStat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        value,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: AppColors.text,
        ),
      ),
      const SizedBox(height: 1),
      Text(label, style: const TextStyle(fontSize: 10, color: AppColors.faint)),
    ],
  );
}

class _MonthButton extends StatelessWidget {
  const _MonthButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.bgSoft,
    borderRadius: BorderRadius.circular(9),
    child: InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: onTap,
      child: SizedBox(
        width: 30,
        height: 30,
        child: Icon(icon, size: 18, color: AppColors.muted),
      ),
    ),
  );
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.number,
    required this.hours,
    required this.chosen,
    required this.isToday,
    required this.onTap,
  });

  final int number;
  final int hours;
  final bool chosen;
  final bool isToday;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = hours > 0;
    final background = chosen
        ? AppColors.mint
        : enabled
        ? AppColors.panelAlt
        : Colors.transparent;
    final border = chosen
        ? Border.all(color: AppColors.mint)
        : Border.all(color: enabled ? AppColors.border : Colors.transparent);
    return Tooltip(
      message: enabled ? '$hours 小时录像' : '无录像',
      waitDuration: const Duration(milliseconds: 450),
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(9),
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: onTap,
          hoverColor: AppColors.mint.withValues(alpha: 0.08),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(9),
              border: border,
            ),
            padding: const EdgeInsets.all(2),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '$number',
                    style: TextStyle(
                      height: 1.1,
                      fontSize: 13,
                      fontWeight: chosen ? FontWeight.w700 : FontWeight.w500,
                      color: chosen
                          ? const Color(0xFF04221C)
                          : enabled
                          ? AppColors.text
                          : AppColors.faint,
                    ),
                  ),
                  if (enabled) ...[
                    const SizedBox(height: 3),
                    Text(
                      '$hours 小时',
                      style: TextStyle(
                        height: 1.15,
                        fontSize: 8.5,
                        letterSpacing: 0.1,
                        color: chosen
                            ? const Color(0xFF04221C).withValues(alpha: 0.55)
                            : AppColors.faint,
                      ),
                    ),
                  ] else if (isToday)
                    Container(
                      width: 3,
                      height: 3,
                      margin: const EdgeInsets.only(top: 3),
                      decoration: const BoxDecoration(
                        color: AppColors.amber,
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

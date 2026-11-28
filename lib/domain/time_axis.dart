/// 时间换算：全链路使用 epoch 秒，展示层固定按 UTC+8（北京时间）解释。
///
/// 禁止使用 `DateTime.now().timeZoneOffset` / `toLocal()`，否则换一台非 UTC+8
/// 的电脑就会显示错时间。
library;

const int cstOffsetSeconds = 8 * 3600;
const int clipSeconds = 60;
const int hourSeconds = 3600;

/// 把 epoch 秒转成北京时间的墙上时间（返回的 [DateTime] 字段即北京时间）。
DateTime cstTimeOfEpoch(int epoch) => DateTime.fromMillisecondsSinceEpoch(
  epoch * 1000,
  isUtc: true,
).add(const Duration(seconds: cstOffsetSeconds));

/// epoch 秒 -> `HH:MM:SS`（UTC+8）。
String clockOfEpoch(int epoch) {
  final time = cstTimeOfEpoch(epoch);
  return '${_two(time.hour)}:${_two(time.minute)}:${_two(time.second)}';
}

/// epoch 秒 -> `YYYY-MM-DD HH:MM`（UTC+8）。
String dateTimeLabel(int epoch) {
  final time = cstTimeOfEpoch(epoch);
  return '${time.year}-${_two(time.month)}-${_two(time.day)} '
      '${_two(time.hour)}:${_two(time.minute)}';
}

/// 本小时内第 [secondsInHour] 秒对应的墙上时间；超出范围夹紧到 `[0, 3599]`，
/// 避免小时末显示成下一小时的 00:00:00。
String clockInHour(int hourStart, double secondsInHour) {
  final second = secondsInHour.floor().clamp(0, hourSeconds - 1);
  return clockOfEpoch(hourStart + second);
}

/// 片段所在小时起点。仅用于容错兜底，正常路径应直接使用目录名解析结果。
int hourStartOfEpoch(int epoch) => epoch - (epoch % hourSeconds);

String _two(int value) => value.toString().padLeft(2, '0');

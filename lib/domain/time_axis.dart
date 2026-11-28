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

/// 本小时内第 [secondsInHour] 秒对应的墙上时间；超出范围夹紧到 `[0, 3599]`，
/// 避免小时末显示成下一小时的 00:00:00。
String clockInHour(int hourStart, double secondsInHour) {
  final second = secondsInHour.floor().clamp(0, hourSeconds - 1);
  return clockOfEpoch(hourStart + second);
}

/// 小时内一个落点的定位结果。
class HourPosition {
  const HourPosition({
    required this.index,
    required this.offsetSeconds,
    required this.inGap,
  });

  /// 片段下标（0 起）。
  final int index;

  /// 片段内偏移（0–59 秒）。
  final int offsetSeconds;

  /// 目标时间是否落在缺片空洞里；此时 [index]/[offsetSeconds] 指向空洞之后的
  /// 下一片段开头（尾部空洞则指向末片末尾）。
  final bool inGap;

  @override
  String toString() => 'HourPosition($index, $offsetSeconds, gap: $inGap)';
}

/// 一小时内的片段起点表：负责“小时内秒数 → 片段 + 偏移”的换算与空洞判断。
///
/// 只接收 EPOCH 起点，构造期校验严格递增且落在本小时内——乱序或跨小时的脏数据
/// 直接抛 [ArgumentError]，不留到拖动路径上才发现。
class HourRuler {
  HourRuler({required this.hourStart, required List<int> starts})
    : _starts = List<int>.unmodifiable(starts) {
    var previous = -1;
    for (final start in _starts) {
      final relative = start - hourStart;
      if (relative < 0 || relative >= hourSeconds || start <= previous) {
        throw ArgumentError('片段起点必须落在本小时内且严格递增：$start');
      }
      previous = start;
    }
  }

  final int hourStart;
  final List<int> _starts;

  int get length => _starts.length;
  bool get isEmpty => _starts.isEmpty;

  /// 第 [index] 个片段在本小时内的起点（秒）。
  int startInHour(int index) => _starts[index] - hourStart;

  /// [index] 片段与前一（或小时起点）之间缺失的秒数；0 表示紧挨着。
  int gapBefore(int index) {
    final previousEnd = index == 0 ? 0 : startInHour(index - 1) + clipSeconds;
    return (startInHour(index) - previousEnd).clamp(0, hourSeconds);
  }

  /// 把小时内秒数 [secondsInHour] 定位到片段。
  ///
  /// 空洞（含首片之前、片间、末片之后）返回 [HourPosition.inGap] 为 true，
  /// 并指向空洞之后可播放的位置。
  HourPosition? locate(double secondsInHour) {
    if (_starts.isEmpty) return null;
    final target = secondsInHour.clamp(0, hourSeconds - 0.001);
    var index = -1;
    for (var i = 0; i < _starts.length; i++) {
      if (startInHour(i) <= target) {
        index = i;
      } else {
        break;
      }
    }
    if (index < 0) {
      return const HourPosition(index: 0, offsetSeconds: 0, inGap: true);
    }
    final offset = target - startInHour(index);
    if (offset >= clipSeconds) {
      if (index + 1 < _starts.length) {
        return HourPosition(index: index + 1, offsetSeconds: 0, inGap: true);
      }
      return HourPosition(
        index: index,
        offsetSeconds: clipSeconds - 1,
        inGap: true,
      );
    }
    return HourPosition(
      index: index,
      offsetSeconds: offset.floor().clamp(0, clipSeconds - 1),
      inGap: false,
    );
  }
}

String _two(int value) => value.toString().padLeft(2, '0');

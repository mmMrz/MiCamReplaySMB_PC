/// 录像文件与小时目录的纯解析函数（无 IO，可 100% 单测）。
///
/// 命名规则：`<MAC>/<YYYYMMDDHH>/<MM>M<SS>S_<EPOCH>.mp4`。
/// `EPOCH` 是唯一权威时间；文件名前缀只用于显示与交叉校验。
library;

/// 一个录像片段的解析结果。
class ClipName {
  const ClipName({
    required this.fileName,
    required this.minuteOffset,
    required this.secondOffset,
    required this.epoch,
  });

  final String fileName;
  final int minuteOffset;
  final int secondOffset;

  /// 片段开始的 Unix 秒级时间戳（权威时间）。
  final int epoch;

  int get offsetSeconds => minuteOffset * 60 + secondOffset;
}

final RegExp _clipRe = RegExp(
  r'^(\d{2})M(\d{2})S_(\d{10})\.mp4$',
  caseSensitive: false,
);
final RegExp _hourRe = RegExp(r'^\d{10}$');
final RegExp _macRe = RegExp(r'^[0-9A-Fa-f]{12}$');

/// 解析片段文件名；不符合小米命名规则时返回 null。
ClipName? parseClipName(String fileName) {
  final match = _clipRe.firstMatch(fileName);
  if (match == null) return null;
  final minute = int.parse(match[1]!);
  final second = int.parse(match[2]!);
  final epoch = int.parse(match[3]!);
  if (minute > 59 || second > 59 || epoch <= 0) return null;
  return ClipName(
    fileName: fileName,
    minuteOffset: minute,
    secondOffset: second,
    epoch: epoch,
  );
}

/// 解析小时目录名 `YYYYMMDDHH`，返回小时起点 epoch（UTC+8）；非法返回 null。
int? parseHourDir(String name) {
  if (!_hourRe.hasMatch(name)) return null;
  final year = int.parse(name.substring(0, 4));
  final month = int.parse(name.substring(4, 6));
  final day = int.parse(name.substring(6, 8));
  final hour = int.parse(name.substring(8, 10));
  if (year < 2001 || month < 1 || month > 12 || day < 1 || day > 31) {
    return null;
  }
  // 先用 UTC 归一化，再回读字段；20260230 / 2026091524 这类越界值会被识别。
  final wall = DateTime.utc(year, month, day, hour);
  if (wall.year != year ||
      wall.month != month ||
      wall.day != day ||
      wall.hour != hour) {
    return null;
  }
  return wall.subtract(const Duration(hours: 8)).millisecondsSinceEpoch ~/ 1000;
}

/// 目录名是否形如摄像头 MAC（12 位十六进制）。
bool isMacName(String name) => _macRe.hasMatch(name);

/// 共享内相对路径拼接：去掉首尾斜杠、忽略空片段，统一用正斜杠。
///
/// SMB 路径分隔符只能是 `/`，文件名里也不会出现 `\`，所以中间的 Windows 风格
/// 分隔符一并换成 `/`，避免界面与日志里出现两种写法。
String joinSmbPath(Iterable<String> parts) {
  final cleaned = <String>[];
  for (final part in parts) {
    final value = part
        .trim()
        .replaceAll(RegExp(r'^[/\\]+|[/\\]+$'), '')
        .replaceAll('\\', '/')
        .replaceAll(RegExp(r'/+'), '/');
    if (value.isNotEmpty) cleaned.add(value);
  }
  return cleaned.join('/');
}

/// 展示层格式化：体积、时钟。全部为纯函数，便于单测。
library;

const int _kb = 1024;
const int _mb = _kb * 1024;
const int _gb = _mb * 1024;

/// 字节数 -> `1.50 GB` / `248.0 MB` / `1.5 KB`；0 或负数显示 `0 MB`。
String formatBytes(int bytes) {
  if (bytes <= 0) return '0 MB';
  if (bytes >= _gb) return '${(bytes / _gb).toStringAsFixed(2)} GB';
  if (bytes >= _mb) {
    final megabytes = bytes / _mb;
    // 1023.96 MB 会被四舍五入成 `1024.0 MB`，这种临界值进位成 GB 更直观。
    if ((megabytes * 10).round() >= 10240) {
      return '${(bytes / _gb).toStringAsFixed(2)} GB';
    }
    return '${megabytes.toStringAsFixed(1)} MB';
  }
  return '${(bytes / _kb).toStringAsFixed(1)} KB';
}

/// 一小时内所有片段的总体积；为 0 时返回空串，便于标题里直接省略。
String formatSumSize(int bytes) => bytes <= 0 ? '' : formatBytes(bytes);

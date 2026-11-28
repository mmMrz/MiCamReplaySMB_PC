import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../app/session_controller.dart';

/// 整小时轨道：横向 0–3600 秒，亮块=已缓存，暗块=待下载，空隙=缺片。
///
/// 拖动过程回调 [onPreview] 更新时钟/段号，并可用 [onScrubStart] 通知上层
/// 开始实时预览；松手时回调 [onSeek] 做最终定位。
class HourTrack extends StatelessWidget {
  const HourTrack({
    super.key,
    required this.clips,
    required this.hourStart,
    required this.position,
    required this.cached,
    required this.onPreview,
    required this.onSeek,
    this.onScrubStart,
  });

  final List<ClipRecord> clips;
  final int hourStart;
  final double position;
  final List<bool> cached;
  final ValueChanged<double> onPreview;
  final ValueChanged<int> onSeek;

  /// 首次按下（开始拖动）时回调，用于暂停播放并进入拖动预览状态。
  final ValueChanged<double>? onScrubStart;

  double _secondsAt(Offset point, double width) =>
      width <= 0 ? 0 : (point.dx / width).clamp(0.0, 1.0) * 3600;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (event) => onSeek(
        hourStart +
            _secondsAt(event.localPosition, constraints.maxWidth).floor(),
      ),
      onHorizontalDragStart: (event) {
        final seconds = _secondsAt(event.localPosition, constraints.maxWidth);
        (onScrubStart ?? onPreview)(seconds);
      },
      onHorizontalDragUpdate: (event) =>
          onPreview(_secondsAt(event.localPosition, constraints.maxWidth)),
      onHorizontalDragEnd: (event) => onSeek(
        hourStart +
            _secondsAt(event.localPosition, constraints.maxWidth).floor(),
      ),
      child: CustomPaint(
        size: Size(constraints.maxWidth, 48),
        painter: _HourTrackPainter(
          clips: clips,
          cached: cached,
          hourStart: hourStart,
          position: position,
          primary: Theme.of(context).colorScheme.primary,
          empty: Theme.of(context).colorScheme.surfaceContainerHighest,
        ),
      ),
    ),
  );
}

class _HourTrackPainter extends CustomPainter {
  const _HourTrackPainter({
    required this.clips,
    required this.cached,
    required this.hourStart,
    required this.position,
    required this.primary,
    required this.empty,
  });

  final List<ClipRecord> clips;
  final List<bool> cached;
  final int hourStart;
  final double position;
  final Color primary;
  final Color empty;

  @override
  void paint(Canvas canvas, Size size) {
    const top = 8.0;
    const height = 28.0;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, top, size.width, height),
        const Radius.circular(5),
      ),
      Paint()..color = empty,
    );
    for (var minute = 5; minute < 60; minute += 5) {
      final x = size.width * minute / 60;
      canvas.drawLine(
        Offset(x, top),
        Offset(x, top + height),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.24)
          ..strokeWidth = 1,
      );
    }
    for (var i = 0; i < clips.length; i++) {
      final clip = clips[i];
      final start = (clip.epoch - hourStart).clamp(0, 3600).toDouble();
      final nextStart = i + 1 < clips.length
          ? (clips[i + 1].epoch - hourStart).toDouble()
          : 3600.0;
      // 相邻片段重叠时裁切前一片，缺片时留空。
      final end = math.min(3600.0, math.min(start + 60, nextStart));
      final left = size.width * start / 3600;
      final right = size.width * math.max(start + 1, end) / 3600;
      final color = i < cached.length && cached[i]
          ? primary
          : primary.withValues(alpha: 0.34);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(left, top, math.min(size.width, right), top + height),
          const Radius.circular(4),
        ),
        Paint()..color = color,
      );
    }
    final cursor = size.width * position.clamp(0.0, 3599.0) / 3600;
    final cursorPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 2;
    canvas.drawLine(
      Offset(cursor, 2),
      Offset(cursor, top + height + 3),
      cursorPaint,
    );
    canvas.drawCircle(Offset(cursor, 2), 3, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _HourTrackPainter old) =>
      old.clips != clips ||
      old.cached != cached ||
      old.hourStart != hourStart ||
      old.position != position ||
      old.primary != primary ||
      old.empty != empty;
}

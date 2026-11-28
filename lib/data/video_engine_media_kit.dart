import 'package:flutter/widgets.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../app/video_engine.dart';

/// libmpv（media_kit）实现。HEVC 由 libmpv 自带解码器处理，不依赖系统扩展。
class MediaKitVideoEngine implements VideoEngine, VideoEngineSurface {
  MediaKitVideoEngine() : _player = Player() {
    _controller = VideoController(_player);
  }

  final Player _player;
  late final VideoController _controller;

  @override
  Stream<Duration> get positionStream => _player.stream.position;
  @override
  Stream<bool> get playingStream => _player.stream.playing;
  @override
  Stream<bool> get completedStream => _player.stream.completed;
  @override
  Stream<String> get errorStream => _player.stream.error;

  @override
  Future<void> open(
    String filePath, {
    Duration startAt = Duration.zero,
    bool autoplay = true,
  }) async {
    // 用 Media.start 指定起点，避免 open 之后立刻 seek 落在文件加载之前。
    await _player.open(
      startAt > Duration.zero
          ? Media(filePath, start: startAt)
          : Media(filePath),
      play: autoplay,
    );
  }

  @override
  Future<void> play() => _player.play();
  @override
  Future<void> pause() => _player.pause();
  @override
  Future<void> seek(Duration position) => _player.seek(position);

  /// [volume] 取 0–100，与界面上的百分比一致。
  @override
  Future<void> setVolume(double volume) =>
      _player.setVolume(volume.clamp(0, 100));

  @override
  Widget buildSurface() =>
      Video(controller: _controller, controls: NoVideoControls);

  @override
  Future<void> dispose() async {
    await _player.dispose();
  }
}

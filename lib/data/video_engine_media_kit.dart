import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../app/video_engine.dart';

/// libmpv（media_kit）实现。HEVC 由 libmpv 自带解码器处理，不依赖系统扩展。
///
/// 换段采用“双播放器预加载”：新片段在后台静音起播，等第一帧真正解出来之后
/// 再把画面切到前台，旧播放器继续显示上一帧直到切换完成，避免跨分钟时黑闪。
class MediaKitVideoEngine implements VideoEngine, VideoEngineSurface {
  MediaKitVideoEngine() {
    _activeController = VideoController(_active);
    _visible.value = _activeController;
    _bind(_active);
  }

  /// 当前正在显示的播放器。
  late Player _active = Player();
  late VideoController _activeController;

  /// 后台预加载中的播放器，尚未显示。
  Player? _standby;
  VideoController? _standbyVideo;

  /// 画面当前应绑定哪个播放器；交换播放器时只改这个值。
  final ValueNotifier<VideoController?> _visible = ValueNotifier(null);

  final StreamController<Duration> _position = StreamController.broadcast();
  final StreamController<bool> _playing = StreamController.broadcast();
  final StreamController<bool> _completed = StreamController.broadcast();
  final StreamController<String> _error = StreamController.broadcast();

  List<StreamSubscription<dynamic>> _subs = const [];
  double _volume = 100;
  bool _hasOpened = false;
  int _openSeq = 0;
  Future<void> _chain = Future.value();
  bool _disposed = false;

  Player _createPlayer() => Player();

  /// 把事件源切到指定播放器，并补发一次当前状态，避免界面停在旧播放器上。
  void _bind(Player player) {
    for (final sub in _subs) {
      unawaited(sub.cancel());
    }
    _subs = [
      player.stream.position.listen(_position.add),
      player.stream.playing.listen(_playing.add),
      player.stream.completed.listen(_completed.add),
      player.stream.error.listen(_error.add),
    ];
    _position.add(player.state.position);
    _playing.add(player.state.playing);
    if (player.state.completed) _completed.add(true);
  }

  @override
  Stream<Duration> get positionStream => _position.stream;
  @override
  Stream<bool> get playingStream => _playing.stream;
  @override
  Stream<bool> get completedStream => _completed.stream;
  @override
  Stream<String> get errorStream => _error.stream;

  @override
  Future<void> open(
    String filePath, {
    Duration startAt = Duration.zero,
    bool autoplay = true,
  }) {
    final seq = ++_openSeq;
    // 串行执行，避免两个 open 同时操作同一个后台播放器。
    final result = _chain.then(
      (_) => _doOpen(seq, filePath, startAt, autoplay),
    );
    _chain = result.catchError((_) {});
    return result;
  }

  Future<void> _doOpen(
    int seq,
    String filePath,
    Duration startAt,
    bool autoplay,
  ) async {
    if (_disposed || seq != _openSeq) return;
    final media = startAt > Duration.zero
        ? Media(filePath, start: startAt)
        : Media(filePath);

    // 第一次装载没有旧画面可保留，直接在当前播放器上打开。
    if (!_hasOpened) {
      _hasOpened = true;
      await _waitController(_activeController);
      await _active.setVolume(0);
      await _active.open(media, play: true);
      await _waitFirstFrame(_active);
      if (!autoplay) await _active.pause();
      await _active.setVolume(_volume);
      return;
    }

    final next = _standby ?? _createPlayer();
    final nextVideo = _standbyVideo ?? VideoController(next);
    _standby = next;
    _standbyVideo = nextVideo;

    // 静音起播：既能把第一帧解出来，又不会和正在显示的旧片段声音重叠。
    await _waitController(nextVideo);
    await next.setVolume(0);
    await next.open(media, play: true);
    await _waitFirstFrame(next);
    if (_disposed || seq != _openSeq) {
      // 已经有更新的定位请求：本次作废，播放器留在后台待下次复用。
      await next.pause();
      return;
    }

    final old = _active;
    _active = next;
    _activeController = nextVideo;
    _standby = null;
    _standbyVideo = null;

    _bind(next);
    _visible.value = nextVideo;
    if (!autoplay) await next.pause();
    await next.setVolume(_volume);

    _retire(old);
  }

  /// 等视频输出挂到 Flutter 纹理上，否则可能出现“打开了但没有画面”的竞态。
  Future<void> _waitController(VideoController controller) async {
    final deadline = DateTime.now().add(const Duration(milliseconds: 800));
    while (!_disposed &&
        controller.id.value == null &&
        DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 16));
    }
  }

  /// 等首帧真正可用：先等视频参数解析出来，再给纹理一点出帧时间。
  Future<void> _waitFirstFrame(Player player) async {
    final deadline = DateTime.now().add(const Duration(milliseconds: 1500));
    while (!_disposed && DateTime.now().isBefore(deadline)) {
      if ((player.state.videoParams.w ?? 0) > 0) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
  }

  /// 旧播放器延后释放：等新播放器的纹理真正上屏后再关闭，避免切换瞬间变黑。
  void _retire(Player player) {
    unawaited(() async {
      try {
        await player.pause();
        await Future<void>.delayed(const Duration(milliseconds: 500));
        await player.dispose();
      } catch (_) {
        // 释放失败不影响播放。
      }
    }());
  }

  @override
  Future<void> play() => _active.play();
  @override
  Future<void> pause() => _active.pause();
  @override
  Future<void> seek(Duration position) => _active.seek(position);

  /// [volume] 取 0–100，与界面上的百分比一致。
  @override
  Future<void> setVolume(double volume) async {
    _volume = volume.clamp(0, 100);
    await _active.setVolume(_volume);
    final standby = _standby;
    if (standby != null) unawaited(standby.setVolume(_volume));
  }

  @override
  Widget buildSurface() => ValueListenableBuilder<VideoController?>(
    valueListenable: _visible,
    builder: (context, controller, _) {
      if (controller == null) return const SizedBox.expand();
      return Video(
        // 换播放器时强制换一个新的纹理组件，避免复用旧纹理。
        key: ValueKey(controller),
        controller: controller,
        controls: NoVideoControls,
      );
    },
  );

  @override
  Future<void> dispose() async {
    _disposed = true;
    for (final sub in _subs) {
      await sub.cancel();
    }
    _subs = const [];
    await _position.close();
    await _playing.close();
    await _completed.close();
    await _error.close();
    final standby = _standby;
    _standby = null;
    await _active.dispose();
    await standby?.dispose();
  }
}

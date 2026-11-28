import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../app/video_engine.dart';

/// libmpv（media_kit）实现。HEVC 由 libmpv 自带解码器处理，不依赖系统扩展。
///
/// 换段采用“双播放器 + 常驻双纹理”：
/// - 两个播放器各有一个始终挂在界面上的 Video，隐藏的那个继续保持纹理有效；
/// - 新片段在隐藏播放器里静音起播，等首帧真正解出来后再切换显示；
/// - 全程不销毁、不重建 Video 组件，避免切换瞬间纹理为空导致闪黑。
class MediaKitVideoEngine implements VideoEngine, VideoEngineSurface {
  MediaKitVideoEngine() {
    _players = [Player(), Player()];
    _controllers = [for (final player in _players) VideoController(player)];
    _bind(_players[0]);
  }

  late final List<Player> _players;
  late final List<VideoController> _controllers;

  final StreamController<Duration> _position = StreamController.broadcast();
  final StreamController<bool> _playing = StreamController.broadcast();
  final StreamController<bool> _completed = StreamController.broadcast();
  final StreamController<String> _error = StreamController.broadcast();

  List<StreamSubscription<dynamic>> _subs = const [];
  double _volume = 100;
  int _activeSlot = 0;
  bool _hasOpened = false;
  int _openSeq = 0;
  Future<void> _chain = Future.value();
  bool _disposed = false;

  /// 当前显示第几个播放器的纹理。
  final ValueNotifier<int> _visibleSlot = ValueNotifier(0);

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

    final target = _hasOpened ? 1 - _activeSlot : _activeSlot;
    final player = _players[target];
    final controller = _controllers[target];

    // 新片段一律在“非当前显示”的播放器里准备，旧画面继续显示。
    await _waitController(controller);
    await player.setVolume(0);
    await player.open(media, play: true);
    await _waitFirstFrame(player);
    if (_disposed || seq != _openSeq) {
      // 已经有更新的定位请求：本次作废，播放器留在后台待下次复用。
      await player.pause();
      return;
    }

    if (!autoplay) await player.pause();
    await player.setVolume(_volume);

    if (_hasOpened && target != _activeSlot) {
      final old = _players[_activeSlot];
      _activeSlot = target;
      // 先停止旧播放器，避免新旧两路声音叠加；它的纹理保留最后一帧。
      unawaited(old.pause());
    }
    _hasOpened = true;
    _bind(player);
    _visibleSlot.value = _activeSlot;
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

  Player get _active => _players[_activeSlot];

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
  }

  @override
  Widget buildSurface() => ValueListenableBuilder<int>(
    valueListenable: _visibleSlot,
    builder: (context, active, _) => Stack(
      fit: StackFit.expand,
      children: [
        for (var i = 0; i < _controllers.length; i++)
          Opacity(
            opacity: i == active ? 1 : 0,
            // 两个 Video 始终挂载，切换时只改透明度，不重建纹理。
            child: Video(
              key: ValueKey(_controllers[i]),
              controller: _controllers[i],
              controls: NoVideoControls,
            ),
          ),
      ],
    ),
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
    for (final player in _players) {
      await player.dispose();
    }
  }
}

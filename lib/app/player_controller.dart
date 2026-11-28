import 'dart:async';

import 'package:dart_smb2/dart_smb2.dart' as smb2;
import 'package:flutter/foundation.dart';

import '../data/clip_cache.dart';
import '../data/smb_service.dart';
import 'session_controller.dart';
import 'video_engine.dart';

/// 播放编排：按 EPOCH 顺序串起一小时内的片段，负责下载、切段、预取与 seek。
class PlayerController extends ChangeNotifier {
  PlayerController({
    required this.engine,
    required this.cache,
    required this.smb,
    required this.session,
  });

  final VideoEngine engine;
  final ClipCache cache;
  final SmbService smb;
  final SmbSession session;

  final List<StreamSubscription<dynamic>> _subscriptions = [];
  List<ClipRecord> clips = [];
  String mac = '';
  String hourDir = '';
  int hourStart = 0;
  int clipIndex = -1;
  Duration clipPosition = Duration.zero;
  bool isPlaying = false;
  bool busy = false;
  bool finished = false;
  bool _scanning = false;
  String? error;
  String? notice;
  int downloadReceived = 0;
  int downloadTotal = 0;
  List<bool> cachedStatus = [];

  smb2.Smb2CancelToken? _downloadToken;
  smb2.Smb2CancelToken? _prefetchToken;
  int? _prefetchIndex;
  Timer? _noticeTimer;
  bool _shutDown = false;
  bool _started = false;
  double _volume = 100;
  int _lastPositionNotifyMs = -1000;
  int _lastPositionValueMs = 0;
  int _lastProgressNotifyMs = 0;
  int _handledCompletedIndex = -1;
  Future<void> _opQueue = Future<void>.value();

  /// 内核操作串行化：连续拖动/切段时避免两个 open 同时落到同一个 player 上。
  Future<T> _enqueue<T>(Future<T> Function() operation) {
    final result = _opQueue.then((_) => operation());
    _opQueue = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  bool get canInteract => _started && clipIndex >= 0;

  /// 是否正在做任何会阻塞的操作（扫描缓存或下载当前片段）。
  bool get isWorking => busy || _scanning;

  VideoEngineSurface get surface => engine as VideoEngineSurface;

  double get timelineSeconds => clipIndex < 0
      ? 0
      : (clips[clipIndex].epoch -
                hourStart +
                clipPosition.inMilliseconds / 1000)
            .clamp(0, 3600);

  String get segmentLabel =>
      clipIndex < 0 ? '—' : '第 ${clipIndex + 1} 段 / 共 ${clips.length} 段';

  int get cachedCount => cachedStatus.where((ready) => ready).length;

  String get downloadLabel {
    if (_scanning) return '正在检查本地缓存…';
    if (!busy) {
      return cachedCount == clips.length && clips.isNotEmpty
          ? '已全部缓存'
          : '已缓存 $cachedCount / ${clips.length} 段';
    }
    final percent = downloadTotal > 0
        ? (downloadReceived * 100 / downloadTotal).clamp(0, 100).round()
        : null;
    return percent == null ? '正在下载当前片段…' : '正在下载 $percent%';
  }

  void listen() {
    _subscriptions.add(
      engine.positionStream.listen((value) {
        clipPosition = value;
        // 引擎位置事件可能 30–60 Hz；界面 250 ms 刷新一次即可，否则整页重建会掉帧。
        final now = DateTime.now().millisecondsSinceEpoch;
        final jumpedBack = value.inMilliseconds < _lastPositionValueMs;
        _lastPositionValueMs = value.inMilliseconds;
        if (jumpedBack || now - _lastPositionNotifyMs >= 250) {
          _lastPositionNotifyMs = now;
          notifyListeners();
        }
      }),
    );
    _subscriptions.add(
      engine.playingStream.listen((value) {
        isPlaying = value;
        notifyListeners();
      }),
    );
    _subscriptions.add(
      engine.completedStream.listen((value) {
        if (!value || finished || busy) return;
        // 迟到的 completed（刚切到新片段时）位置还在开头，直接忽略。
        if (clipPosition.inMilliseconds < 55000) return;
        // 同一个片段的 completed 只处理一次，避免 EOS 重复触发连跳两段。
        if (clipIndex == _handledCompletedIndex) return;
        _handledCompletedIndex = clipIndex;
        _openNext();
      }),
    );
    _subscriptions.add(
      engine.errorStream.listen((message) {
        if (message.trim().isEmpty) return;
        error = '播放失败：$message';
        notifyListeners();
      }),
    );
  }

  Future<void> start({
    required List<ClipRecord> clips,
    required String mac,
    required String hourDir,
    required int hourStart,
    int? epoch,
  }) async {
    if (_shutDown) return;
    this.clips = clips;
    this.mac = mac;
    this.hourDir = hourDir;
    this.hourStart = hourStart;
    finished = false;
    error = null;
    _started = false;
    cache.protect(mac, hourDir);
    cachedStatus = List<bool>.filled(clips.length, false);
    _scanning = true;
    notifyListeners();
    try {
      await Future.wait([
        for (var i = 0; i < clips.length; i++)
          cache
              .getIfPresent(
                mac,
                hourDir,
                clips[i].name,
                expectedSize: clips[i].size > 0 ? clips[i].size : null,
              )
              .then((file) {
                if (file != null && i < cachedStatus.length) {
                  cachedStatus[i] = true;
                }
              }),
      ]);
      if (_shutDown) return;
      notifyListeners();
      _scanning = false;
      _started = true;
      await seekTo(epoch ?? hourStart);
    } catch (e) {
      error = '初始化播放失败：$e';
      busy = false;
      notifyListeners();
    } finally {
      _scanning = false;
    }
  }

  Future<void> seekTo(int epoch) async {
    if (!_started || clips.isEmpty) return;
    final target = epoch.clamp(hourStart, hourStart + 3599);
    var index = -1;
    for (var i = 0; i < clips.length; i++) {
      if (clips[i].epoch <= target && target < clips[i].epoch + 60) {
        index = i;
      }
    }
    var offsetSeconds = index >= 0 ? target - clips[index].epoch : 0;
    if (index < 0) {
      index = clips.indexWhere((clip) => clip.epoch > target);
      if (index < 0) {
        // 超出末片段：停在末片末尾并标记播完。
        index = clips.length - 1;
        offsetSeconds = 59;
        finished = true;
      } else {
        _showGapNotice(target, clips[index].epoch);
      }
    } else {
      finished = false;
    }
    final offset = Duration(seconds: offsetSeconds.clamp(0, 59));
    if (index == clipIndex && error == null) {
      _handledCompletedIndex = -1;
      clipPosition = offset;
      await _enqueue(() => engine.seek(offset));
      if (finished) await engine.pause();
      notifyListeners();
      return;
    }
    _handledCompletedIndex = -1;
    await _open(index, offset, autoplay: !finished);
  }

  /// 相对当前位置跳转（键盘 ←/→、J/L）。
  Future<void> seekRelative(int seconds) =>
      seekTo((timelineSeconds + seconds).round() + hourStart);

  Future<void> jumpToHourStart() => seekTo(hourStart);

  /// 重新加载当前片段（下载失败/解码失败后由界面上的“重试”触发）。
  Future<void> retry() async {
    if (clips.isEmpty) return;
    if (!_started) {
      await start(
        clips: clips,
        mac: mac,
        hourDir: hourDir,
        hourStart: hourStart,
      );
      return;
    }
    final index = clipIndex < 0 ? 0 : clipIndex;
    await _open(index, clipPosition, autoplay: true);
  }

  Future<void> togglePlayback() async {
    if (!canInteract) return;
    if (finished) {
      finished = false;
      await seekTo(hourStart);
      return;
    }
    if (isPlaying) {
      await _enqueue(engine.pause);
    } else {
      await _enqueue(engine.play);
    }
  }

  Future<void> setVolume(double value) async {
    _volume = value.clamp(0, 100);
    await _enqueue(() => engine.setVolume(_volume));
    notifyListeners();
  }

  double get volume => _volume;
  Future<void> volumeUp() => setVolume(_volume + 5);
  Future<void> volumeDown() => setVolume(_volume - 5);

  Future<void> _openNext() async {
    if (_shutDown || busy) return;
    if (clipIndex + 1 >= clips.length) {
      finished = true;
      clipPosition = const Duration(seconds: 59);
      notifyListeners();
      return;
    }
    await _open(clipIndex + 1, Duration.zero, autoplay: true);
  }

  Future<void> _open(
    int index,
    Duration offset, {
    required bool autoplay,
  }) async {
    if (_shutDown) return;
    if (_prefetchIndex != index) _cancelPrefetch();
    _downloadToken?.cancel();
    final token = smb2.Smb2CancelToken();
    _downloadToken = token;
    busy = true;
    error = null;
    downloadReceived = 0;
    downloadTotal = clips[index].size;
    notifyListeners();

    final clip = clips[index];
    try {
      final file = await cache.ensure(
        mac: mac,
        hour: hourDir,
        clipName: clip.name,
        expectedSize: clip.size > 0 ? clip.size : null,
        download: (destination, onProgress) => smb.download(
          session,
          clip.remotePath,
          destination,
          cancelToken: token,
          onProgress: onProgress,
        ),
        onProgress: (received, total) {
          if (_downloadToken != token) return;
          downloadReceived = received;
          downloadTotal = total;
          final now = DateTime.now().millisecondsSinceEpoch;
          if (now - _lastProgressNotifyMs >= 300 || received >= total) {
            _lastProgressNotifyMs = now;
            notifyListeners();
          }
        },
      );
      if (_shutDown || _downloadToken != token) return;
      await _enqueue(
        () => engine.open(file.path, startAt: offset, autoplay: autoplay),
      );
      if (_shutDown || _downloadToken != token) return;
      await engine.setVolume(_volume);
      if (_shutDown) return;
      clipIndex = index;
      clipPosition = offset;
      if (index < cachedStatus.length && !cachedStatus[index]) {
        cachedStatus = [...cachedStatus]..[index] = true;
      }
      notifyListeners();
      _prefetchFrom(index + 1);
    } catch (e) {
      if (e is SmbFailure && e.cancelled) return;
      if (_downloadToken != token) return;
      // 记录失败的目标片段，重试时仍针对它，而不是退回上一段。
      clipIndex = index;
      clipPosition = offset;
      error = '这一片段加载失败：$e';
      isPlaying = false;
      unawaited(_enqueue(engine.pause));
    } finally {
      if (_downloadToken == token) {
        _downloadToken = null;
        busy = false;
        notifyListeners();
      }
    }
  }

  /// 顺序补齐后面的片段（一次只下载一个），失败即停止，不打扰当前播放。
  void _prefetchFrom(int index) {
    if (index >= clips.length) return;
    if (_prefetchIndex == index || _prefetchToken != null) return;
    final token = smb2.Smb2CancelToken();
    _prefetchToken = token;
    _prefetchIndex = index;
    unawaited(_runPrefetch(index, token));
  }

  Future<void> _runPrefetch(int index, smb2.Smb2CancelToken token) async {
    final clip = clips[index];
    try {
      await cache.ensure(
        mac: mac,
        hour: hourDir,
        clipName: clip.name,
        expectedSize: clip.size > 0 ? clip.size : null,
        download: (destination, onProgress) => smb.download(
          session,
          clip.remotePath,
          destination,
          cancelToken: token,
          onProgress: onProgress,
        ),
      );
      if (_shutDown || _prefetchToken != token) return;
      if (index < cachedStatus.length) {
        cachedStatus = [...cachedStatus]..[index] = true;
        notifyListeners();
      }
    } catch (_) {
      // 预取失败不弹错；真正播到该片段时会重新下载并把错误呈现出来。
      return;
    } finally {
      if (_prefetchToken == token) {
        _prefetchToken = null;
        _prefetchIndex = null;
      }
    }
    if (!_shutDown) _prefetchFrom(index + 1);
  }

  void _cancelPrefetch() {
    _prefetchToken?.cancel();
    _prefetchToken = null;
    _prefetchIndex = null;
  }

  void _showGapNotice(int target, int nextStart) {
    final gapStart = _previousClipEnd(target);
    final seconds = (nextStart - gapStart).clamp(0, 3600);
    final count = seconds <= 60 ? 1 : (seconds / 60).round();
    notice = '缺少 $count 段（约 $seconds 秒），已跳到下一段';
    _noticeTimer?.cancel();
    _noticeTimer = Timer(const Duration(seconds: 3), () {
      notice = null;
      if (!_shutDown) notifyListeners();
    });
  }

  int _previousClipEnd(int target) {
    var end = target;
    for (final clip in clips) {
      final clipEnd = clip.epoch + 60;
      if (clipEnd <= target && clipEnd > end) end = clipEnd;
    }
    return end;
  }

  Future<void> shutdown() async {
    _shutDown = true;
    cache.unprotect();
    _noticeTimer?.cancel();
    _downloadToken?.cancel();
    _downloadToken = null;
    _cancelPrefetch();
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await _opQueue.timeout(const Duration(seconds: 3), onTimeout: () {});
    await engine.dispose();
  }

  @override
  void dispose() {
    unawaited(shutdown());
    super.dispose();
  }
}

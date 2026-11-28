import 'dart:async';

import 'package:dart_smb2/dart_smb2.dart' as smb2;

import '../data/clip_cache.dart';
import 'clip_downloader.dart';
import 'models.dart';

/// 顺序补齐后面的片段：一次只下一个，失败即停，绝不打扰当前播放。
///
/// 与 PlayerController 分开，是为了让“预取”这条旁路不牵动播放状态机，
/// 也便于单独替换（例如以后改成并发 2 个）。
class ClipPrefetcher {
  ClipPrefetcher(this.cache, this.download, this.onReady);

  final ClipCache cache;
  final ClipDownloader download;

  /// 某个片段下载完成时回调，用于点亮轨道上的“已缓存”标记。
  final void Function(int index) onReady;

  smb2.Smb2CancelToken? _token;
  int? _index;
  String _mac = '';
  String _hour = '';
  List<ClipRecord> _clips = const [];
  bool _disposed = false;

  /// 当前正在预取的片段下标（没有则为 null）。
  int? get index => _index;

  /// 换一小时时调用：取消上一小时的预取并记住新上下文。
  void prepare({
    required String mac,
    required String hour,
    required List<ClipRecord> clips,
  }) {
    cancel();
    _mac = mac;
    _hour = hour;
    _clips = clips;
  }

  /// 从 [index] 开始往后补；已有任务时不重复启动。
  void from(int index) {
    if (_disposed || index >= _clips.length) return;
    if (_index == index || _token != null) return;
    final token = smb2.Smb2CancelToken();
    _token = token;
    _index = index;
    unawaited(_run(index, token));
  }

  void cancel() {
    _token?.cancel();
    _token = null;
    _index = null;
  }

  void dispose() {
    _disposed = true;
    cancel();
  }

  Future<void> _run(int index, smb2.Smb2CancelToken token) async {
    final clip = _clips[index];
    try {
      await cache.ensure(
        mac: _mac,
        hour: _hour,
        clipName: clip.name,
        expectedSize: clip.size > 0 ? clip.size : null,
        download: (destination, onProgress) =>
            download(clip.remotePath, destination, token, onProgress),
      );
      if (_disposed || _token != token) return;
      onReady(index);
    } catch (_) {
      // 预取失败不弹错；真正播到该片段时会重新下载并呈现错误。
      return;
    } finally {
      if (_token == token) {
        _token = null;
        _index = null;
      }
    }
    if (!_disposed) from(index + 1);
  }
}

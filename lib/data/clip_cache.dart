import 'dart:io';

import 'package:path/path.dart' as p;

import '../domain/naming.dart';

/// 磁盘级片段缓存：`<root>/<MAC>/<YYYYMMDDHH>/<片段>.mp4`。
///
/// 职责只有三件：命中查询、下载落盘（原子）、超额淘汰。
/// 命中要求“大小与源文件一致”，避免把写入中断的截断文件当成可播放文件。
class ClipCache {
  ClipCache({required this.root, this.maxBytes = 2 * 1024 * 1024 * 1024});

  final Directory root;
  int maxBytes;
  String? _protectedPrefix;
  final Map<String, Future<File>> _pending = {};
  final Map<String, int> _sizes = {};
  final Map<String, DateTime> _lastUsed = {};
  Future<void>? _loadFuture;
  bool _loaded = false;
  int _totalBytes = 0;

  /// 扫描时无法读取的条目数；大于 0 表示占用统计可能偏低。
  int _scanSkipped = 0;

  bool get scanIncomplete => _scanSkipped > 0;

  /// 清空缓存时自增；在途下载发现代际变化后放弃提交，避免“清完又冒出来”。
  int _generation = 0;

  /// 保护当前正在观看的小时不被淘汰。
  void protect(String mac, String hour) =>
      _protectedPrefix = p.join(mac.toUpperCase(), hour);

  /// 离开播放页后解除保护，让 LRU 能正常回收旧小时。
  void unprotect() => _protectedPrefix = null;

  Future<File?> getIfPresent(
    String mac,
    String hour,
    String clipName, {
    int? expectedSize,
  }) async {
    await _loadCache();
    final file = _file(mac, hour, clipName);
    if (!await file.exists()) {
      _forget(file);
      return null;
    }
    final size = await file.length();
    if (size == 0 || (expectedSize != null && size != expectedSize)) {
      await _deleteQuietly(file);
      _forget(file);
      return null;
    }
    if (_sizes[file.path] == null) _totalBytes += size;
    _sizes[file.path] = size;
    _lastUsed[file.path] = DateTime.now();
    return file;
  }

  Future<File> ensure({
    required String mac,
    required String hour,
    required String clipName,
    required Future<void> Function(
      String destination,
      void Function(int received, int total)? onProgress,
    )
    download,
    int? expectedSize,
    void Function(int received, int total)? onProgress,
  }) async {
    final cached = await getIfPresent(
      mac,
      hour,
      clipName,
      expectedSize: expectedSize,
    );
    if (cached != null) return cached;

    final target = _file(mac, hour, clipName);
    final key = target.path;
    final existing = _pending[key];
    if (existing != null) return existing;

    final generation = _generation;
    final future = () async {
      await target.parent.create(recursive: true);
      final part = File('$key.part');
      try {
        await download(part.path, onProgress);
        if (await part.length() == 0) {
          throw const FileSystemException('下载内容为空');
        }
        if (expectedSize != null && await part.length() != expectedSize) {
          throw const FileSystemException('下载文件大小与远端信息不一致');
        }
        if (generation != _generation) {
          throw const FileSystemException('缓存已被清空，本次下载作废');
        }
        if (await target.exists()) await target.delete();
        await part.rename(target.path);
        final size = await target.length();
        if (_sizes[key] == null) _totalBytes += size;
        _sizes[key] = size;
        _lastUsed[key] = DateTime.now();
        await _evict();
        return target;
      } catch (_) {
        await _deleteQuietly(part);
        rethrow;
      } finally {
        _pending.remove(key);
      }
    }();
    _pending[key] = future;
    return future;
  }

  Future<int> measureOnDisk() async {
    await _loadCache();
    return _totalBytes;
  }

  /// 清空内存索引后重新扫盘，返回真实占用（外部删除或上次统计之后使用）。
  Future<int> rescan() async {
    _sizes.clear();
    _lastUsed.clear();
    _totalBytes = 0;
    _loaded = false;
    _loadFuture = null;
    await _loadCache();
    return _totalBytes;
  }

  Future<void> clear({
    void Function(int deleted, int total)? onProgress,
  }) async {
    _generation++;
    _pending.clear();
    final files = <File>[];
    try {
      if (await root.exists()) {
        await for (final entity in root.list(
          recursive: true,
          followLinks: false,
        )) {
          if (entity is File) files.add(entity);
        }
      }
    } catch (_) {}
    onProgress?.call(0, files.length);
    for (var i = 0; i < files.length; i++) {
      await _deleteQuietly(files[i]);
      if (i % 10 == 0) onProgress?.call(i, files.length);
    }
    onProgress?.call(files.length, files.length);
    _sizes.clear();
    _lastUsed.clear();
    _totalBytes = 0;
    _loaded = true;
  }

  Future<void> enforceLimit() => _evict();

  File _file(String mac, String hour, String clipName) {
    if (!isMacName(mac) || parseHourDir(hour) == null) {
      throw const FormatException('录像缓存路径参数无效');
    }
    if (parseClipName(clipName) == null) {
      throw const FormatException('录像片段名无效');
    }
    return File(p.join(root.path, mac.toUpperCase(), hour, clipName));
  }

  Future<void> _evict() async {
    await _loadCache();
    final candidates =
        _sizes.keys.where((path) {
          final protected = _protectedPrefix;
          if (protected == null) return true;
          return !p
              .relative(path, from: root.path)
              .startsWith('$protected${p.separator}');
        }).toList()..sort(
          (a, b) => (_lastUsed[a] ?? DateTime(0)).compareTo(
            _lastUsed[b] ?? DateTime(0),
          ),
        );
    for (final path in candidates) {
      if (_totalBytes <= maxBytes) break;
      final file = File(path);
      if (await _deleteQuietly(file)) {
        _forget(file);
      }
    }
  }

  Future<void> _loadCache() {
    if (_loaded) return Future<void>.value();
    return _loadFuture ??= _scanCache();
  }

  Future<void> _scanCache() async {
    _scanSkipped = 0;
    try {
      if (!await root.exists()) return;
      await for (final entity in root.list(
        recursive: true,
        followLinks: false,
      )) {
        if (entity is! File) continue;
        if (entity.path.endsWith('.part')) {
          await _deleteQuietly(entity);
          continue;
        }
        try {
          final stat = await entity.stat();
          if (stat.size <= 0) {
            await _deleteQuietly(entity);
            continue;
          }
          _sizes[entity.path] = stat.size;
          _lastUsed[entity.path] = stat.modified;
          _totalBytes += stat.size;
        } catch (_) {
          // 单个文件读不到不影响整体索引，但说明统计不完整。
          _scanSkipped++;
        }
      }
    } catch (_) {
      // 目录不存在/无权限时按空缓存处理，并标记统计不完整。
      _scanSkipped++;
    } finally {
      _loaded = true;
      _loadFuture = null;
    }
  }

  Future<bool> _deleteQuietly(File file) async {
    try {
      if (await file.exists()) await file.delete();
      return true;
    } catch (_) {
      return false;
    }
  }

  void _forget(File file) {
    _totalBytes -= _sizes.remove(file.path) ?? 0;
    _lastUsed.remove(file.path);
  }
}

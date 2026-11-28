import 'dart:async';
import 'dart:io';

import 'package:dart_smb2/dart_smb2.dart' as smb;

import '../domain/naming.dart';

class SmbFailure implements Exception {
  const SmbFailure(this.message, {this.cancelled = false});
  final String message;
  final bool cancelled;
  @override
  String toString() => message;
}

class SmbEntry {
  const SmbEntry({required this.name, required this.isDirectory, this.size});
  final String name;
  final bool isDirectory;
  final int? size;
}

class SmbSession {
  const SmbSession(this.id, this.server, this.share, this.pool);
  final String id;
  final String server;
  final String share;
  final smb.Smb2Pool pool;
}

class SmbService {
  final Map<String, SmbSession> _sessions = {};
  String? _activeSessionId;
  SmbSession? get currentSession =>
      _activeSessionId == null ? null : _sessions[_activeSessionId];

  Future<SmbSession> connect({
    required String server,
    required String share,
    String? username,
    String? password,
  }) async {
    final host = server.trim();
    final shareName = share.trim();
    if (host.isEmpty || shareName.isEmpty) {
      throw const SmbFailure('请填写服务器地址和共享名。');
    }
    final connecting = smb.Smb2Pool.connect(
      host: host,
      share: shareName,
      user: username == null || username.trim().isEmpty
          ? null
          : username.trim(),
      password: username == null || username.trim().isEmpty
          ? null
          : (password ?? ''),
      workers: 2,
    );
    final pool = await _guard(
      () => connecting,
      timeout: const Duration(seconds: 12),
      onTimeout: () {
        // timeout 不会取消底层连接：等它真正建立后再关掉，避免连接池泄漏。
        connecting.then(_disconnectQuietly).ignore();
      },
    );
    final session = SmbSession(
      '${host.toLowerCase()}|$shareName',
      host,
      shareName,
      pool,
    );
    try {
      // 连接成功不等于共享可读，先列一次根目录验证权限。
      await list(session, '');
    } catch (_) {
      await _disconnectQuietly(pool);
      rethrow;
    }
    final previous = _sessions[session.id];
    final active = currentSession;
    _sessions[session.id] = session;
    _activeSessionId = session.id;
    // 新会话建好之后再释放旧 pool：同一共享就替换，换服务器则关掉上一条，
    // 避免同时留着两条 SMB 连接把 worker 与句柄耗光。
    if (previous != null) unawaited(_disconnectQuietly(previous.pool));
    if (active != null && active.id != session.id) {
      _sessions.remove(active.id);
      unawaited(_disconnectQuietly(active.pool));
    }
    return session;
  }

  Future<List<SmbEntry>> list(SmbSession session, String relativePath) async {
    final entries = await _guard(
      () => session.pool.listDirectory(_poolPath(relativePath)),
      timeout: const Duration(seconds: 12),
    );
    final result = [
      for (final item in entries)
        if (item.name != '.' && item.name != '..')
          SmbEntry(
            name: item.name,
            isDirectory: item.isDirectory,
            size: item.isDirectory ? null : item.size,
          ),
    ];
    result.sort((a, b) {
      if (a.isDirectory != b.isDirectory) return a.isDirectory ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return result;
  }

  Future<void> download(
    SmbSession session,
    String remotePath,
    String destination, {
    smb.Smb2CancelToken? cancelToken,
    void Function(int received, int total)? onProgress,
  }) async {
    try {
      await _guard(
        () => session.pool.downloadToFile(
          _poolPath(remotePath),
          destination,
          cancelToken: cancelToken,
          onProgress: onProgress,
        ),
        timeout: const Duration(minutes: 5),
      );
    } catch (_) {
      // 超时或失败时主动取消，避免底层把数据继续写进已删除的 .part。
      cancelToken?.cancel();
      rethrow;
    }
  }

  Future<void> disconnect(SmbSession session) async {
    _sessions.remove(session.id);
    if (_activeSessionId == session.id) _activeSessionId = null;
    await _disconnectQuietly(session.pool);
  }

  Future<void> closeAll() async {
    final sessions = _sessions.values.toList();
    _sessions.clear();
    _activeSessionId = null;
    await Future.wait(sessions.map((s) => _disconnectQuietly(s.pool)));
  }

  Future<void> _disconnectQuietly(smb.Smb2Pool pool) async {
    try {
      await pool.disconnect();
    } catch (_) {
      // 关闭阶段尽力而为：进程退出/pool 已断开不应阻断流程。
    }
  }

  String _poolPath(String path) {
    if (path.length > 1000 ||
        RegExp(r'[\x00-\x1F\x7F]').hasMatch(path) ||
        path.startsWith('/') ||
        path.startsWith('\\')) {
      throw const SmbFailure('目录路径无效或过长。');
    }
    final normalized = path.replaceAll('\\', '/');
    if (normalized.split('/').any((part) => part == '.' || part == '..')) {
      throw const SmbFailure('目录路径无效。');
    }
    return joinSmbPath([normalized]);
  }

  Future<T> _guard<T>(
    Future<T> Function() action, {
    Duration? timeout,
    void Function()? onTimeout,
  }) async {
    try {
      final future = action();
      return await (timeout == null ? future : future.timeout(timeout));
    } on TimeoutException {
      onTimeout?.call();
      throw const SmbFailure('操作超时：请确认 NAS 在线且 445 端口可达。');
    } on SocketException {
      throw const SmbFailure('无法连接到服务器：请检查地址、网络和 445 端口。');
    } on OSError {
      throw const SmbFailure('网络操作失败，请检查连接后重试。');
    } on FormatException {
      throw const SmbFailure('路径格式不正确。');
    } on smb.Smb2Exception catch (error) {
      switch (error.type) {
        case smb.Smb2ErrorType.auth:
          throw const SmbFailure('认证失败：请检查账号和密码。');
        case smb.Smb2ErrorType.notFound:
          throw const SmbFailure('找不到共享或目录：请确认名称和路径。');
        case smb.Smb2ErrorType.accessDenied:
          throw const SmbFailure('访问被拒绝：当前账号没有读取权限。');
        case smb.Smb2ErrorType.timeout:
          throw const SmbFailure('连接超时：请确认 NAS 在线且 445 端口可达。');
        case smb.Smb2ErrorType.cancelled:
          throw const SmbFailure('', cancelled: true);
        default:
          throw SmbFailure('SMB 操作失败：${error.message}');
      }
    }
  }
}

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/clip_cache.dart';
import '../data/config_store.dart';
import '../data/connection_store.dart';
import '../data/smb_service.dart';
import '../data/video_engine_media_kit.dart';
import '../domain/naming.dart';
import '../domain/time_axis.dart';
import 'player_controller.dart';

/// 一小时内的一个片段（已从 SMB 目录信息补上体积与远端路径）。
class ClipRecord {
  const ClipRecord({
    required this.name,
    required this.epoch,
    required this.size,
    required this.remotePath,
  });

  final String name;
  final int epoch;
  final int size;
  final String remotePath;
}

class BrowserEntry {
  const BrowserEntry(this.name, this.isDirectory);
  final String name;
  final bool isDirectory;
}

class RecentConnection {
  const RecentConnection(this.server, this.share, this.username, this.password);
  final String server;
  final String share;
  final String username;
  final String password;

  String get displayName => '\\\\$server\\$share';
}

class SessionFailure implements Exception {
  const SessionFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

/// 会话状态中心：连接、根目录、设备、月历与片段索引。
///
/// `ready == true` 表示“已连接且已选好录像根目录”，根视图据此在登录页与
/// 主界面之间切换——不再依赖路由跳转，断开连接只需把状态改回去。
class SessionController extends ChangeNotifier {
  SessionController(this._smb, this._connections, this._config, this._cache);

  final SmbService _smb;
  final ConnectionStore _connections;
  final ConfigStore _config;
  final ClipCache _cache;
  SmbSession? _session;

  String rootPath = '';
  List<String> devices = [];
  String? device;
  DateTime? selectedDate;
  Map<int, List<String>> hoursByDate = {};
  int? selectedHour;
  List<ClipRecord> clips = [];
  bool busy = false;
  bool ready = false;
  String? error;

  /// 用户手动断开后置为 true：即便本地还保存着根目录，也不要自动重连，
  /// 否则“断开连接”会立刻被自动登录抵消。
  bool suppressAutoConnect = false;

  bool get connected => _session != null;

  String get connectionLabel {
    final current = _session;
    return current == null ? '未连接' : '\\\\${current.server}\\${current.share}';
  }

  String get cachePath => _cache.root.path;

  List<RecentConnection> get recentConnections => [
    for (final item in _connections.load())
      RecentConnection(item.server, item.share, item.username, item.password),
  ];

  /// 上次成功使用的连接（用于登录页预填与自动连接）。
  RecentConnection? get preferredConnection {
    final saved = _config.load();
    final all = recentConnections;
    for (final item in all) {
      if (AppConfig.connectionKey(item.server, item.share) ==
          AppConfig.connectionKey(saved.server, saved.share)) {
        return item;
      }
    }
    return all.isEmpty ? null : all.first;
  }

  String savedRootFor(String server, String share) {
    final saved = _config.load();
    if (saved.server == server &&
        saved.share == share &&
        saved.rootPath.isNotEmpty) {
      return saved.rootPath;
    }
    return saved.rootFor(server, share);
  }

  String savedDeviceFor(String server, String share) =>
      _config.load().deviceFor(server, share);

  int get cacheMaxBytes => _config.load().cacheMaxBytes;
  Future<int> cacheSize() => _cache.measureOnDisk();

  void saveConnection(
    String server,
    String share,
    String username,
    String password,
  ) {
    _connections.save(
      SavedConnection(server, share, username, password, DateTime.now()),
    );
  }

  void removeConnection(String server, String share) {
    final record = _connections
        .load()
        .where((item) => item.server == server && item.share == share)
        .firstOrNull;
    if (record != null) _connections.remove(record);
    notifyListeners();
  }

  void saveRoot(String server, String share, String path, String? lastDevice) {
    final old = _config.load();
    _config.save(
      old.withConnection(
        server: server,
        share: share,
        rootPath: path,
        lastDevice: lastDevice ?? '',
      ),
    );
  }

  void saveLastDevice(String value) {
    final old = _config.load();
    if (old.server.isEmpty || old.share.isEmpty) return;
    _config.save(
      old.withConnection(
        server: old.server,
        share: old.share,
        rootPath: old.rootPath,
        lastDevice: value,
      ),
    );
  }

  Future<void> setCacheMaxBytes(int value) async {
    final old = _config.load();
    _config.save(
      AppConfig(
        server: old.server,
        share: old.share,
        rootPath: old.rootPath,
        lastDevice: old.lastDevice,
        cacheMaxBytes: value,
        roots: old.roots,
        devices: old.devices,
      ),
    );
    _cache.maxBytes = value;
    await _cache.enforceLimit();
  }

  Future<void> clearCache({
    void Function(int deleted, int total)? onProgress,
  }) => _cache.clear(onProgress: onProgress);

  PlayerController createPlayerController() {
    final current = _session;
    if (current == null) throw const SessionFailure('请先连接服务器。');
    return PlayerController(
      engine: MediaKitVideoEngine(),
      cache: _cache,
      smb: _smb,
      session: current,
    );
  }

  Future<void> connect({
    required String server,
    required String share,
    String? username,
    String? password,
  }) async {
    busy = true;
    ready = false;
    suppressAutoConnect = false;
    error = null;
    notifyListeners();
    try {
      _session = await _smb.connect(
        server: server,
        share: share,
        username: username,
        password: password,
      );
    } on SmbFailure catch (e) {
      error = e.message;
      throw SessionFailure(e.message);
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<List<BrowserEntry>> browse(String path) async {
    final current = _session;
    if (current == null) throw const SessionFailure('请先连接服务器。');
    final entries = await _list(current, path);
    return [
      for (final item in entries) BrowserEntry(item.name, item.isDirectory),
    ];
  }

  Future<void> selectRoot(String path) async {
    rootPath = path;
    await loadDevices();
  }

  /// 标记“连接 + 根目录”都就绪，根视图切到主界面。
  void markReady() {
    ready = true;
    notifyListeners();
  }

  Future<void> loadDevices({String? preferredDevice}) async {
    final current = _session;
    if (current == null) return;
    busy = true;
    error = null;
    notifyListeners();
    try {
      final entries = await _list(current, rootPath);
      devices =
          entries
              .where((entry) => entry.isDirectory && isMacName(entry.name))
              .map((entry) => entry.name.toUpperCase())
              .toList()
            ..sort();
      // 允许用户直接把某个摄像头目录选成根目录（README 明确支持）。
      if (devices.isEmpty && isMacName(_lastSegment(rootPath))) {
        devices = [_lastSegment(rootPath).toUpperCase()];
      }
      final keep = device;
      if (keep != null && devices.contains(keep)) {
        device = keep;
      } else if (preferredDevice != null && devices.contains(preferredDevice)) {
        device = preferredDevice;
      } else {
        device = devices.isEmpty ? null : devices.first;
      }
      await loadCalendar();
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> loadCalendar() async {
    final current = _session;
    final selected = device;
    if (current == null || selected == null) {
      hoursByDate = {};
      selectedDate = null;
      notifyListeners();
      return;
    }
    final dirs = await _list(current, _devicePath(selected));
    final hours = <int, List<String>>{};
    for (final entry in dirs.where((item) => item.isDirectory)) {
      final start = parseHourDir(entry.name);
      if (start == null) continue;
      final date = cstTimeOfEpoch(start);
      final key = date.year * 10000 + date.month * 100 + date.day;
      (hours[key] ??= []).add(entry.name);
    }
    for (final day in hours.values) {
      day.sort();
    }
    hoursByDate = hours;
    final keepDate = selectedDate;
    if (keepDate != null && hours.containsKey(_keyOf(keepDate))) {
      selectedDate = keepDate;
    } else {
      selectedDate = hours.isEmpty
          ? null
          : _dateFromKey(hours.keys.reduce((a, b) => a > b ? a : b));
    }
    selectedHour = null;
    clips = [];
    notifyListeners();
  }

  Future<void> selectDevice(String value) async {
    if (value.isEmpty) return;
    device = value;
    selectedDate = null;
    await loadCalendar();
  }

  void clearError() {
    if (error == null) return;
    error = null;
    notifyListeners();
  }

  Future<void> disconnect() async {
    final current = _session;
    _session = null;
    ready = false;
    busy = false;
    error = null;
    suppressAutoConnect = true;
    rootPath = '';
    devices = [];
    device = null;
    selectedDate = null;
    hoursByDate = {};
    selectedHour = null;
    clips = [];
    notifyListeners();
    if (current != null) await _smb.disconnect(current);
  }

  Future<void> selectDate(DateTime value) async {
    selectedDate = DateTime(value.year, value.month, value.day);
    selectedHour = null;
    clips = [];
    notifyListeners();
  }

  List<String> hoursFor(DateTime? date) {
    if (date == null) return [];
    return hoursByDate[_keyOf(date)] ?? [];
  }

  Future<void> selectHour(String hourDir) async {
    final current = _session;
    final selected = device;
    if (current == null || selected == null) return;
    final start = parseHourDir(hourDir);
    if (start == null) return;
    busy = true;
    error = null;
    notifyListeners();
    try {
      final hourPath = joinSmbPath([_devicePath(selected), hourDir]);
      final entries = await _list(current, hourPath);
      final unique = <int, ClipRecord>{};
      for (final entry in entries.where((item) => !item.isDirectory)) {
        final clip = parseClipName(entry.name);
        if (clip == null ||
            clip.epoch < start ||
            clip.epoch >= start + hourSeconds) {
          continue;
        }
        final record = ClipRecord(
          name: clip.fileName,
          epoch: clip.epoch,
          size: entry.size ?? 0,
          remotePath: joinSmbPath([hourPath, entry.name]),
        );
        final previous = unique[record.epoch];
        if (previous == null || record.size > previous.size) {
          unique[record.epoch] = record;
        }
      }
      selectedHour = start;
      clips = unique.values.toList()
        ..sort((a, b) => a.epoch.compareTo(b.epoch));
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<List<SmbEntry>> _list(SmbSession session, String path) async {
    try {
      return await _smb.list(session, path);
    } on SmbFailure catch (e) {
      error = e.message;
      notifyListeners();
      throw SessionFailure(e.message);
    }
  }

  int _keyOf(DateTime date) => date.year * 10000 + date.month * 100 + date.day;

  /// 根目录本身就是摄像头目录时，不再拼一层 MAC。
  String _devicePath(String mac) => isMacName(_lastSegment(rootPath))
      ? rootPath
      : joinSmbPath([rootPath, mac]);

  String _lastSegment(String path) =>
      path
          .split(RegExp(r'[\\/]'))
          .where((part) => part.isNotEmpty)
          .lastOrNull ??
      '';

  DateTime _dateFromKey(int key) =>
      DateTime(key ~/ 10000, key ~/ 100 % 100, key % 100);

  @override
  void dispose() {
    unawaited(_smb.closeAll());
    super.dispose();
  }
}

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

/// 应用配置：按连接（server/share）分别记住录像根目录与最后使用的摄像头，
/// 切换 NAS 时不会互相覆盖。
class AppConfig {
  const AppConfig({
    this.server = '',
    this.share = '',
    this.rootPath = '',
    this.lastDevice = '',
    this.cacheMaxBytes = 2 * 1024 * 1024 * 1024,
    this.roots = const {},
    this.devices = const {},
  });

  final String server;
  final String share;
  final String rootPath;
  final String lastDevice;
  final int cacheMaxBytes;

  /// 连接键 -> 共享内录像根目录。
  final Map<String, String> roots;

  /// 连接键 -> 最后使用的摄像头 MAC。
  final Map<String, String> devices;

  static String connectionKey(String server, String share) =>
      '${server.trim().toLowerCase()}|${share.trim()}';

  String rootFor(String server, String share) {
    final key = connectionKey(server, share);
    final mapped = roots[key];
    if (mapped != null && mapped.isNotEmpty) return mapped;
    return connectionKey(this.server, this.share) == key ? rootPath : '';
  }

  String deviceFor(String server, String share) {
    final key = connectionKey(server, share);
    final mapped = devices[key];
    if (mapped != null) return mapped;
    return connectionKey(this.server, this.share) == key ? lastDevice : '';
  }

  /// 只改缓存上限，其余字段（含按连接保存的根目录/设备）原样保留。
  AppConfig copyWith({int? cacheMaxBytes}) => AppConfig(
    server: server,
    share: share,
    rootPath: rootPath,
    lastDevice: lastDevice,
    cacheMaxBytes: cacheMaxBytes ?? this.cacheMaxBytes,
    roots: roots,
    devices: devices,
  );

  AppConfig withConnection({
    required String server,
    required String share,
    required String rootPath,
    required String lastDevice,
  }) {
    final key = connectionKey(server, share);
    return AppConfig(
      server: server,
      share: share,
      rootPath: rootPath,
      lastDevice: lastDevice,
      cacheMaxBytes: cacheMaxBytes,
      roots: {...roots, key: rootPath},
      devices: {...devices, key: lastDevice},
    );
  }

  factory AppConfig.fromJson(Map<String, dynamic> json) => AppConfig(
    server: json['server'] as String? ?? '',
    share: json['share'] as String? ?? '',
    rootPath: json['rootPath'] as String? ?? '',
    lastDevice: json['lastDevice'] as String? ?? '',
    cacheMaxBytes: _validCacheBytes(json['cacheMaxBytes']),
    roots: _stringMap(json['roots']),
    devices: _stringMap(json['devices']),
  );

  Map<String, Object> toJson() => {
    'server': server,
    'share': share,
    'rootPath': rootPath,
    'lastDevice': lastDevice,
    'cacheMaxBytes': cacheMaxBytes,
    'roots': roots,
    'devices': devices,
  };

  static Map<String, String> _stringMap(Object? value) {
    if (value is! Map) return const {};
    final result = <String, String>{};
    value.forEach((key, item) {
      if (key is String && item is String) result[key] = item;
    });
    return result;
  }

  static int _validCacheBytes(Object? value) {
    const allowedGb = [1, 2, 4, 8];
    if (value is int) {
      for (final gb in allowedGb) {
        if (value == gb * 1024 * 1024 * 1024) return value;
      }
    }
    return 2 * 1024 * 1024 * 1024;
  }
}

class ConfigStore {
  ConfigStore({Directory? directory})
    : _file = File(
        p.join(
          (directory ??
                  Directory(
                    p.join(
                      Platform.environment['APPDATA'] ?? '.',
                      'MiCamReplayPC',
                    ),
                  ))
              .path,
          'config.json',
        ),
      ) {
    _file.parent.createSync(recursive: true);
  }

  final File _file;

  AppConfig load() {
    // 主文件损坏时用 .tmp 兜底；两个都坏则回到默认值，绝不抛给 UI。
    for (final file in [_file, File('${_file.path}.tmp')]) {
      if (!file.existsSync()) continue;
      try {
        final decoded = jsonDecode(file.readAsStringSync());
        if (decoded is Map<String, dynamic>) return AppConfig.fromJson(decoded);
      } catch (_) {}
    }
    return const AppConfig();
  }

  void save(AppConfig config) {
    final temp = File('${_file.path}.tmp');
    temp.writeAsStringSync(jsonEncode(config.toJson()), flush: true);
    try {
      temp.renameSync(_file.path);
    } on FileSystemException {
      if (_file.existsSync()) _file.deleteSync();
      temp.renameSync(_file.path);
    }
  }
}

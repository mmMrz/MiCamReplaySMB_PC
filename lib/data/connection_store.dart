import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

class SavedConnection {
  const SavedConnection(
    this.server,
    this.share,
    this.username,
    this.password,
    this.usedAt,
  );
  final String server;
  final String share;
  final String username;
  final String password;
  final DateTime usedAt;
}

class ConnectionStore {
  ConnectionStore({Directory? directory})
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
          'connections.json',
        ),
      ) {
    _file.parent.createSync(recursive: true);
  }

  final File _file;
  static const _key = 0x5A;

  List<SavedConnection> load() {
    for (final file in [_file, File('${_file.path}.tmp')]) {
      if (!file.existsSync()) continue;
      try {
        final records = jsonDecode(file.readAsStringSync()) as List<dynamic>;
        final result = <SavedConnection>[];
        final seen = <String>{};
        for (final item in records) {
          if (item is! Map<String, dynamic>) continue;
          try {
            final connection = SavedConnection(
              item['server'] as String,
              item['share'] as String,
              item['username'] as String? ?? '',
              _decode(item['password'] as String? ?? ''),
              DateTime.tryParse(item['usedAt'] as String? ?? '') ??
                  DateTime.now(),
            );
            // 旧版本可能写入过重复记录；按 server+share 去重，保留最新一条。
            if (seen.add(
              '${connection.server.toLowerCase()}|${connection.share}',
            )) {
              result.add(connection);
            }
          } catch (_) {}
        }
        return result;
      } catch (_) {
        // 主文件损坏时继续尝试 .tmp 兜底。
      }
    }
    return [];
  }

  void save(SavedConnection connection) {
    final records = load()
        .where(
          (item) =>
              item.server != connection.server ||
              item.share != connection.share,
        )
        .toList();
    records.insert(0, connection);
    final data = records
        .take(10)
        .map(
          (item) => {
            'server': item.server,
            'share': item.share,
            'username': item.username,
            'password': _encode(item.password),
            'usedAt': item.usedAt.toIso8601String(),
          },
        )
        .toList();
    _write(data);
  }

  void remove(SavedConnection connection) {
    _write(
      load()
          .where(
            (item) =>
                item.server != connection.server ||
                item.share != connection.share,
          )
          .map(
            (item) => {
              'server': item.server,
              'share': item.share,
              'username': item.username,
              'password': _encode(item.password),
              'usedAt': item.usedAt.toIso8601String(),
            },
          )
          .toList(),
    );
  }

  void _write(Object data) {
    final temp = File('${_file.path}.tmp');
    temp.writeAsStringSync(jsonEncode(data), flush: true);
    try {
      temp.renameSync(_file.path);
    } on FileSystemException {
      if (_file.existsSync()) _file.deleteSync();
      temp.renameSync(_file.path);
    }
  }

  String _encode(String value) =>
      base64Encode(utf8.encode(value).map((b) => b ^ _key).toList());
  String _decode(String value) => value.isEmpty
      ? ''
      : utf8.decode(base64Decode(value).map((b) => b ^ _key).toList());
}

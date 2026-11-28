/// 会话层与播放层共用的小模型（纯数据，不含行为）。
library;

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

/// 目录浏览结果（只区分目录/文件，附带文件体积）。
class BrowserEntry {
  const BrowserEntry(this.name, this.isDirectory);
  final String name;
  final bool isDirectory;
}

/// 最近连接记录（密码已解密，仅存在于内存与登录表单）。
class RecentConnection {
  const RecentConnection(this.server, this.share, this.username, this.password);
  final String server;
  final String share;
  final String username;
  final String password;

  String get displayName => '\\\\$server\\$share';
}

/// 面向界面的会话错误（消息可直接展示）。
class SessionFailure implements Exception {
  const SessionFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

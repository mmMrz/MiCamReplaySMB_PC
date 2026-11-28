import 'package:dart_smb2/dart_smb2.dart' as smb2;

/// 下载一个片段所需的全部信息：远端路径、本地目标、取消令牌与进度回调。
///
/// 由会话层提供真实 SMB 实现，测试里换成假实现即可脱离网络验证状态机。
typedef ClipDownloader = Future<void> Function(
  String remotePath,
  String destination,
  smb2.Smb2CancelToken? cancelToken,
  void Function(int received, int total)? onProgress,
);

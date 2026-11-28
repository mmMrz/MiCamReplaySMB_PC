import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../app/session_controller.dart';
import '../domain/format.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.controller});
  final SessionController controller;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late int _maxBytes;
  int? _usedBytes;
  bool _clearing = false;
  int _deletedFiles = 0;
  int _totalFiles = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _maxBytes = widget.controller.cacheMaxBytes;
    _measure();
  }

  Future<void> _measure() async {
    final size = await widget.controller.cacheSize();
    if (mounted) setState(() => _usedBytes = size);
  }

  Future<void> _setLimit(int value) async {
    await widget.controller.setCacheMaxBytes(value);
    setState(() => _maxBytes = value);
  }

  Future<void> _clear() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('清除本地缓存？'),
        content: const Text('已下载的录像片段会被删除，下次播放时重新从 NAS 下载。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('清除'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    setState(() {
      _clearing = true;
      _deletedFiles = 0;
      _totalFiles = 0;
      _error = null;
    });
    try {
      await widget.controller.clearCache(
        onProgress: (deleted, total) {
          if (mounted) {
            setState(() {
              _deletedFiles = deleted;
              _totalFiles = total;
            });
          }
        },
      );
      await _measure();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _clearing = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('设置')),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text('连接', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        ListTile(
          title: const Text('当前连接'),
          subtitle: Text(widget.controller.connectionLabel),
        ),
        ListTile(
          title: const Text('录像根目录'),
          subtitle: Text(
            widget.controller.rootPath.isEmpty
                ? '共享根目录'
                : widget.controller.rootPath,
          ),
        ),
        const Divider(height: 32),
        Text('本地缓存', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        ListTile(
          title: const Text('缓存占用'),
          subtitle: Text(
            _usedBytes == null ? '正在读取…' : formatBytes(_usedBytes!),
          ),
          trailing: IconButton(
            tooltip: '重新统计',
            onPressed: _measure,
            icon: const Icon(Icons.refresh, size: 18),
          ),
        ),
        ListTile(
          title: const Text('容量上限'),
          subtitle: Text(formatBytes(_maxBytes)),
          trailing: DropdownButton<int>(
            value: _maxBytes,
            items: [1, 2, 4, 8]
                .map(
                  (gb) => DropdownMenuItem(
                    value: gb * 1024 * 1024 * 1024,
                    child: Text('$gb GB'),
                  ),
                )
                .toList(),
            onChanged: (value) {
              if (value != null) {
                _setLimit(value);
              }
            },
          ),
        ),
        ListTile(
          title: const Text('缓存目录'),
          subtitle: SelectableText(widget.controller.cachePath),
        ),
        ListTile(
          title: const Text('清除缓存'),
          subtitle: const Text('清除已下载的视频片段'),
          trailing: FilledButton.tonal(
            onPressed: _clearing ? null : _clear,
            child: Text(_clearing ? '正在清除…' : '清除'),
          ),
        ),
        if (_clearing) ...[
          LinearProgressIndicator(
            value: _totalFiles == 0 ? null : _deletedFiles / _totalFiles,
          ),
          Text('已删除 $_deletedFiles / $_totalFiles 个文件'),
        ],
        if (_error != null)
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        const Divider(height: 32),
        ListTile(
          title: const Text('断开并退出'),
          subtitle: const Text('断开所有 SMB 会话后关闭应用'),
          trailing: OutlinedButton(onPressed: _quit, child: const Text('退出')),
        ),
      ],
    ),
  );

  Future<void> _quit() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('断开并退出？'),
        content: const Text('会先断开所有 SMB 会话，本地缓存不会被删除。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('退出'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await widget.controller.disconnect();
    exit(0);
  }
}

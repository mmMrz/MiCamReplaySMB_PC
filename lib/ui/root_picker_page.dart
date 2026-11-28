import 'package:material_ui/material_ui.dart';

import '../app/session_controller.dart';
import '../domain/naming.dart';

class RootPickerPage extends StatefulWidget {
  const RootPickerPage({super.key, required this.controller});
  final SessionController controller;

  @override
  State<RootPickerPage> createState() => _RootPickerPageState();
}

class _RootPickerPageState extends State<RootPickerPage> {
  String _path = '';
  List<BrowserEntry> _entries = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _browse('');
  }

  Future<void> _browse(String path) async {
    setState(() {
      _path = path;
      _loading = true;
      _error = null;
    });
    try {
      final entries = await widget.controller.browse(path);
      if (!mounted) return;
      setState(() {
        // 只列目录：录像根目录必须是目录。
        _entries = entries.where((entry) => entry.isDirectory).toList();
      });
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _join(String name) => _path.isEmpty ? name : '$_path\\$name';

  String _parent() {
    final parts = _path.split('\\')..removeLast();
    return parts.join('\\');
  }

  bool get _looksLikeRoot =>
      _path.toLowerCase().endsWith('xiaomi_camera_videos') ||
      _entries.any((entry) => isMacName(entry.name));

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    return AlertDialog(
      title: const Text('选择录像根目录'),
      content: SizedBox(
        width: (screen.width - 160).clamp(320, 580),
        height: (screen.height - 260).clamp(280, 460),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: '上一级',
                  onPressed: _path.isEmpty || _loading
                      ? null
                      : () => _browse(_parent()),
                  icon: const Icon(Icons.arrow_upward),
                ),
                Expanded(
                  child: SelectableText(
                    _path.isEmpty ? '共享根目录' : _path,
                    maxLines: 1,
                  ),
                ),
                IconButton(
                  tooltip: '刷新',
                  onPressed: _loading ? null : () => _browse(_path),
                  icon: const Icon(Icons.refresh, size: 18),
                ),
              ],
            ),
            if (_loading) const LinearProgressIndicator(minHeight: 2),
            const Divider(height: 1),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => _browse(_path),
                      child: const Text('重试'),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: _entries.isEmpty && !_loading
                  ? const Center(child: Text('这个目录下没有子文件夹'))
                  : ListView(
                      children: [
                        for (final entry in _entries)
                          ListTile(
                            leading: Icon(
                              isMacName(entry.name)
                                  ? Icons.videocam_outlined
                                  : Icons.folder_outlined,
                            ),
                            title: Text(entry.name),
                            onTap: _loading
                                ? null
                                : () => _browse(_join(entry.name)),
                          ),
                      ],
                    ),
            ),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text('进入目标文件夹后，选择当前目录作为录像根目录。'),
            ),
            if (_looksLikeRoot)
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '这里看起来就是录像根目录。',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: _loading ? null : () => Navigator.pop(context, _path),
          child: const Text('选择当前目录'),
        ),
      ],
    );
  }
}

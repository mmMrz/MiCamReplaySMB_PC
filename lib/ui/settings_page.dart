import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../app/session_controller.dart';
import '../domain/format.dart';
import 'app_theme.dart';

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
  Widget build(BuildContext context) {
    final used = _usedBytes ?? 0;
    final ratio = _maxBytes <= 0 ? 0.0 : (used / _maxBytes).clamp(0.0, 1.0);
    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 32),
            children: [
              _SectionCard(
                icon: Icons.lan_outlined,
                title: '连接',
                children: [
                  _InfoRow(
                    label: '当前连接',
                    value: widget.controller.connectionLabel,
                  ),
                  const Divider(height: 1),
                  _InfoRow(
                    label: '录像根目录',
                    value: widget.controller.rootPath.isEmpty
                        ? '共享根目录'
                        : widget.controller.rootPath,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _SectionCard(
                icon: Icons.storage_outlined,
                title: '本地缓存',
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              '缓存占用',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            const Spacer(),
                            Text(
                              _usedBytes == null
                                  ? '读取中…'
                                  : '${formatBytes(used)} / ${formatBytes(_maxBytes)}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.text,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 9),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: ratio,
                            minHeight: 5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  _ActionRow(
                    label: '容量上限',
                    detail: '超过上限时优先淘汰最久未使用的片段',
                    trailing: DropdownButton<int>(
                      value: _maxBytes,
                      borderRadius: BorderRadius.circular(10),
                      dropdownColor: AppColors.panelAlt,
                      underline: const SizedBox.shrink(),
                      items: [1, 2, 4, 8]
                          .map(
                            (gb) => DropdownMenuItem(
                              value: gb * 1024 * 1024 * 1024,
                              child: Text('$gb GB'),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) _setLimit(value);
                      },
                    ),
                  ),
                  const Divider(height: 1),
                  _ActionRow(
                    label: '缓存目录',
                    detail: widget.controller.cachePath,
                    detailSelectable: true,
                    trailing: IconButton(
                      tooltip: '重新统计',
                      onPressed: _measure,
                      icon: const Icon(Icons.refresh, size: 18),
                    ),
                  ),
                  const Divider(height: 1),
                  if (_clearing)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Text('正在清除缓存…'),
                              const Spacer(),
                              Text(
                                '$_deletedFiles / $_totalFiles',
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: _totalFiles == 0
                                  ? null
                                  : _deletedFiles / _totalFiles,
                              minHeight: 4,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    _ActionRow(
                      label: '清除缓存',
                      detail: '删除已下载的视频片段，缓存目录与配置保留',
                      trailing: OutlinedButton(
                        onPressed: _clear,
                        child: const Text('清除'),
                      ),
                    ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                      child: Text(
                        _error!,
                        style: const TextStyle(
                          color: AppColors.danger,
                          fontSize: 12,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              _SectionCard(
                icon: Icons.power_settings_new,
                title: '应用',
                children: [
                  _ActionRow(
                    label: '断开并退出',
                    detail: '断开所有 SMB 会话后关闭应用，缓存不会被删除',
                    trailing: OutlinedButton(
                      onPressed: _quit,
                      child: const Text('退出'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              const Center(
                child: Text(
                  'MiCamReplay PC · 仅在本机处理录像',
                  style: TextStyle(fontSize: 10.5, color: AppColors.faint),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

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

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.icon,
    required this.title,
    required this.children,
  });
  final IconData icon;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: AppColors.panel,
      borderRadius: BorderRadius.circular(AppRadius.large),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Row(
            children: [
              Icon(icon, size: 17, color: AppColors.mint),
              const SizedBox(width: 9),
              Text(title, style: Theme.of(context).textTheme.titleMedium),
            ],
          ),
        ),
        const Divider(height: 1),
        ...children,
      ],
    ),
  );
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
    child: Row(
      children: [
        SizedBox(
          width: 120,
          child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
        ),
        Expanded(
          child: SelectableText(
            value,
            style: const TextStyle(fontSize: 12.5, color: AppColors.text),
          ),
        ),
      ],
    ),
  );
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.label,
    required this.detail,
    required this.trailing,
    this.detailSelectable = false,
  });
  final String label;
  final String detail;
  final Widget trailing;
  final bool detailSelectable;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 2),
              detailSelectable
                  ? SelectableText(
                      detail,
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: AppColors.faint,
                      ),
                    )
                  : Text(
                      detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: AppColors.faint,
                      ),
                    ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        trailing,
      ],
    ),
  );
}

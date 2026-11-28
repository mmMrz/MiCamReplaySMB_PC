import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../app/session_controller.dart';
import '../domain/format.dart';
import 'app_theme.dart';
import 'widgets/settings_tiles.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.controller});
  final SessionController controller;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  static const _gigabyte = 1024 * 1024 * 1024;
  static const _limitGbs = [1, 2, 4, 8];

  late int _maxBytes;
  int? _usedBytes;
  bool _measuring = false;
  bool _clearing = false;
  int _deletedFiles = 0;
  int _totalFiles = 0;
  String? _error;
  String? _limitError;

  @override
  void initState() {
    super.initState();
    _maxBytes = widget.controller.cacheMaxBytes;
    _measure();
  }

  /// 只读内存里的统计；[rescan] 为 true 时重新扫盘（外部删除或换机器后使用）。
  Future<void> _measure({bool rescan = false}) async {
    setState(() => _measuring = true);
    try {
      final size = rescan
          ? await widget.controller.refreshCacheSize()
          : await widget.controller.cacheSize();
      if (mounted) setState(() => _usedBytes = size);
    } catch (error) {
      if (mounted) setState(() => _error = '统计缓存失败：$error');
    } finally {
      if (mounted) setState(() => _measuring = false);
    }
  }

  /// 老配置里可能存着不在下拉列表中的值，补一项，避免 Dropdown 断言崩溃。
  List<int> get _limitValues {
    final values = [for (final gb in _limitGbs) gb * _gigabyte];
    if (!values.contains(_maxBytes)) values.add(_maxBytes);
    values.sort();
    return values;
  }

  Future<void> _setLimit(int value) async {
    try {
      await widget.controller.setCacheMaxBytes(value);
      if (!mounted) return;
      setState(() {
        _maxBytes = value;
        _limitError = null;
      });
      await _measure();
    } catch (error) {
      if (mounted) setState(() => _limitError = '保存上限失败：$error');
    }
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
      await _measure(rescan: true);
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
              SettingsSectionCard(
                icon: Icons.lan_outlined,
                title: '连接',
                children: [
                  SettingsInfoRow(
                    label: '当前连接',
                    value: widget.controller.connectionLabel,
                  ),
                  const Divider(height: 1),
                  SettingsInfoRow(
                    label: '录像根目录',
                    value: widget.controller.rootPath.isEmpty
                        ? '共享根目录'
                        : widget.controller.rootPath,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SettingsSectionCard(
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
                        if (widget.controller.cacheScanIncomplete) ...[
                          const SizedBox(height: 8),
                          const Text(
                            '部分缓存文件无法读取，占用统计可能偏低。',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.amber,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  SettingsActionRow(
                    label: '容量上限',
                    detail: '超过上限时优先淘汰最久未使用的片段',
                    error: _limitError,
                    trailing: DropdownButton<int>(
                      value: _maxBytes,
                      borderRadius: BorderRadius.circular(10),
                      dropdownColor: AppColors.panelAlt,
                      underline: const SizedBox.shrink(),
                      items: [
                        for (final value in _limitValues)
                          DropdownMenuItem(
                            value: value,
                            child: Text('${value ~/ _gigabyte} GB'),
                          ),
                      ],
                      onChanged: (value) {
                        if (value != null && value != _maxBytes) {
                          _setLimit(value);
                        }
                      },
                    ),
                  ),
                  const Divider(height: 1),
                  SettingsActionRow(
                    label: '缓存目录',
                    detail: widget.controller.cachePath,
                    detailSelectable: true,
                    trailing: IconButton(
                      tooltip: '重新统计',
                      onPressed: _measuring
                          ? null
                          : () => _measure(rescan: true),
                      icon: _measuring
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.refresh, size: 18),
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
                    SettingsActionRow(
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
              SettingsSectionCard(
                icon: Icons.power_settings_new,
                title: '应用',
                children: [
                  SettingsActionRow(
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

import 'package:material_ui/material_ui.dart';

import '../app/session_controller.dart';
import 'root_picker_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.controller});
  final SessionController controller;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _form = GlobalKey<FormState>();
  final _server = TextEditingController();
  final _share = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _passwordFocus = FocusNode();
  final _serverFocus = FocusNode();
  bool _remember = true;
  bool _busy = false;
  bool _obscure = true;
  String? _error;
  bool _autoTried = false;

  @override
  void initState() {
    super.initState();
    final saved = widget.controller.preferredConnection;
    if (saved != null) {
      _server.text = saved.server;
      _share.text = saved.share;
      _username.text = saved.username;
      _password.text = saved.password;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _autoTried) return;
      if (widget.controller.suppressAutoConnect) {
        _serverFocus.requestFocus();
        return;
      }
      final connection = widget.controller.preferredConnection;
      if (connection == null) {
        _serverFocus.requestFocus();
        return;
      }
      final root = widget.controller.savedRootFor(
        connection.server,
        connection.share,
      );
      if (root.isEmpty) {
        _serverFocus.requestFocus();
        return;
      }
      _autoTried = true;
      _connect(saved: connection, remember: true);
    });
  }

  @override
  void dispose() {
    _server.dispose();
    _share.dispose();
    _username.dispose();
    _password.dispose();
    _passwordFocus.dispose();
    _serverFocus.dispose();
    super.dispose();
  }

  Future<void> _connect({
    RecentConnection? saved,
    bool remember = false,
  }) async {
    if (_busy) return;
    if (saved == null && !_form.currentState!.validate()) return;
    final server = saved?.server ?? _server.text.trim();
    final share = saved?.share ?? _share.text.trim();
    final username = saved?.username ?? _username.text.trim();
    final password = saved?.password ?? _password.text;
    if (saved != null) {
      _server.text = server;
      _share.text = share;
      _username.text = username;
      _password.text = password;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.controller.connect(
        server: server,
        share: share,
        username: username,
        password: password,
      );
      if (remember && _remember) {
        widget.controller.saveConnection(server, share, username, password);
      }

      var root = '';
      final previousRoot = widget.controller.savedRootFor(server, share);
      if (previousRoot.isNotEmpty) {
        try {
          await widget.controller.selectRoot(previousRoot);
          if (widget.controller.devices.isNotEmpty) {
            root = previousRoot;
            final previousDevice = widget.controller.savedDeviceFor(
              server,
              share,
            );
            await widget.controller.selectDevice(previousDevice);
          }
        } catch (_) {
          root = '';
        }
      }

      if (root.isEmpty) {
        if (!mounted) return;
        final selected = await showDialog<String>(
          context: context,
          barrierDismissible: false,
          builder: (_) => RootPickerPage(controller: widget.controller),
        );
        if (selected == null) {
          await widget.controller.disconnect();
          if (mounted) {
            setState(() => _error = '已取消选择录像根目录，连接已断开。');
          }
          return;
        }
        root = selected;
        await widget.controller.selectRoot(root);
        if (widget.controller.devices.isEmpty) {
          await widget.controller.disconnect();
          if (mounted) {
            setState(() => _error = '这个目录下没有摄像头目录（12 位十六进制命名），请重新选择。');
          }
          return;
        }
      }

      widget.controller.saveRoot(server, share, root, widget.controller.device);
      widget.controller.markReady();
    } on SessionFailure catch (e) {
      if (mounted) {
        setState(() => _error = e.message);
        if (e.message.contains('认证')) _passwordFocus.requestFocus();
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _fillConnection(RecentConnection connection) {
    setState(() {
      _server.text = connection.server;
      _share.text = connection.share;
      _username.text = connection.username;
      _password.text = connection.password;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final recent = widget.controller.recentConnections;
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            padding: const EdgeInsets.all(32),
            shrinkWrap: true,
            children: [
              const Icon(Icons.videocam_outlined, size: 52),
              const SizedBox(height: 12),
              Text(
                '米家回看',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 6),
              Text(
                '连接 NAS 后选择录像目录，全程不映射盘符',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 24),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Form(
                    key: _form,
                    child: Column(
                      children: [
                        TextFormField(
                          controller: _server,
                          focusNode: _serverFocus,
                          textInputAction: TextInputAction.next,
                          autocorrect: false,
                          decoration: const InputDecoration(
                            labelText: '服务器地址',
                            hintText: 'IP 或主机名，例如 nas.local',
                            prefixIcon: Icon(Icons.dns_outlined),
                          ),
                          validator: (v) =>
                              v == null || v.trim().isEmpty ? '请填写服务器地址' : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _share,
                          textInputAction: TextInputAction.next,
                          autocorrect: false,
                          decoration: const InputDecoration(
                            labelText: '共享名',
                            hintText: 'NAS 上的共享文件夹名',
                            prefixIcon: Icon(Icons.folder_shared_outlined),
                          ),
                          validator: (v) =>
                              v == null || v.trim().isEmpty ? '请填写共享名' : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _username,
                          textInputAction: TextInputAction.next,
                          autocorrect: false,
                          decoration: const InputDecoration(
                            labelText: '用户名（匿名访问可留空）',
                            prefixIcon: Icon(Icons.person_outline),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _password,
                          focusNode: _passwordFocus,
                          obscureText: _obscure,
                          autocorrect: false,
                          enableSuggestions: false,
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) => _connect(remember: true),
                          decoration: InputDecoration(
                            labelText: '密码',
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              tooltip: _obscure ? '显示密码' : '隐藏密码',
                              onPressed: () =>
                                  setState(() => _obscure = !_obscure),
                              icon: Icon(
                                _obscure
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                            ),
                          ),
                        ),
                        CheckboxListTile(
                          value: _remember,
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: const Text('记住连接（密码仅本地混淆保存）'),
                          onChanged: (v) =>
                              setState(() => _remember = v ?? true),
                        ),
                        if (_error != null)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Theme.of(context)
                                  .colorScheme
                                  .errorContainer
                                  .withValues(alpha: 0.35),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.error_outline,
                                  size: 18,
                                  color: Theme.of(context).colorScheme.error,
                                ),
                                const SizedBox(width: 8),
                                Expanded(child: Text(_error!)),
                              ],
                            ),
                          ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: _busy
                                ? null
                                : () => _connect(remember: true),
                            icon: _busy
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.link),
                            label: Text(_busy ? '正在连接…' : '连接并选择录像目录'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (recent.isNotEmpty) ...[
                const SizedBox(height: 18),
                Text('最近使用', style: Theme.of(context).textTheme.titleMedium),
                for (final connection in recent)
                  ListTile(
                    enabled: !_busy,
                    leading: const Icon(Icons.history),
                    title: Text(connection.displayName),
                    subtitle: Text(
                      connection.username.isEmpty
                          ? '匿名访问'
                          : connection.username,
                    ),
                    onTap: _busy
                        ? null
                        : () {
                            _fillConnection(connection);
                            _connect(saved: connection, remember: true);
                          },
                    trailing: IconButton(
                      tooltip: '删除这条记录',
                      onPressed: _busy
                          ? null
                          : () => widget.controller.removeConnection(
                              connection.server,
                              connection.share,
                            ),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

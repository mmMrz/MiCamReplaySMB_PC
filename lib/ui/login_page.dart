import 'package:material_ui/material_ui.dart';

import '../app/session_controller.dart';
import 'root_picker_page.dart';
import 'widgets/login_brand.dart';
import 'widgets/login_connection_form.dart';
import 'widgets/recent_connections_card.dart';

/// 连接页：预填上次连接、可一键重连、连接成功后选录像根目录。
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
      if (connection == null ||
          widget.controller
              .savedRootFor(connection.server, connection.share)
              .isEmpty) {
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
    if (saved != null) _fillConnection(saved);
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
            await widget.controller.selectDevice(
              widget.controller.savedDeviceFor(server, share),
            );
          }
        } catch (_) {
          // 上次的根目录可能已改名/删除，退回手动选择。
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
          if (mounted) setState(() => _error = '已取消选择录像根目录，连接已断开。');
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
      if (!mounted) return;
      setState(() => _error = e.message);
      if (e.message.contains('认证')) _passwordFocus.requestFocus();
    } catch (_) {
      if (mounted) setState(() => _error = '连接失败，请检查服务器地址、网络和共享权限后重试。');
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
  Widget build(BuildContext context) => Scaffold(
    body: Stack(
      children: [
        const Positioned.fill(child: LoginBackdrop()),
        SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 980;
              final form = ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    LoginConnectionForm(
                      formKey: _form,
                      server: _server,
                      share: _share,
                      username: _username,
                      password: _password,
                      serverFocus: _serverFocus,
                      passwordFocus: _passwordFocus,
                      busy: _busy,
                      obscure: _obscure,
                      remember: _remember,
                      error: _error,
                      onToggleObscure: () =>
                          setState(() => _obscure = !_obscure),
                      onToggleRemember: () =>
                          setState(() => _remember = !_remember),
                      onSubmit: () => _connect(remember: true),
                    ),
                    if (widget.controller.recentConnections.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      RecentConnectionsCard(
                        connections: widget.controller.recentConnections,
                        busy: _busy,
                        onPick: (connection) {
                          _fillConnection(connection);
                          _connect(saved: connection, remember: true);
                        },
                        onDelete: (connection) =>
                            widget.controller.removeConnection(
                              connection.server,
                              connection.share,
                            ),
                      ),
                    ],
                  ],
                ),
              );
              return Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: wide ? 56 : 24,
                    vertical: wide ? 40 : 28,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1160),
                    child: wide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              const Expanded(
                                flex: 11,
                                child: LoginBrandPanel(compact: false),
                              ),
                              const SizedBox(width: 64),
                              Expanded(flex: 9, child: Center(child: form)),
                            ],
                          )
                        : Column(
                            children: [
                              const LoginBrandPanel(compact: true),
                              const SizedBox(height: 28),
                              form,
                            ],
                          ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    ),
  );
}

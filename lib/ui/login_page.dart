import 'package:material_ui/material_ui.dart';

import '../app/session_controller.dart';
import 'app_theme.dart';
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
    } catch (_) {
      if (mounted) {
        setState(() => _error = '连接失败，请检查服务器地址、网络和共享权限后重试。');
      }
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

  BoxDecoration get _panel => BoxDecoration(
    color: AppColors.panel,
    borderRadius: BorderRadius.circular(AppRadius.large),
    border: Border.all(color: AppColors.border),
    boxShadow: const [
      BoxShadow(
        color: Color(0x33000000),
        blurRadius: 28,
        offset: Offset(0, 18),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: _LoginBackdrop()),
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
                      _buildFormCard(context),
                      if (widget.controller.recentConnections.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        _buildRecentCard(context),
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
                                  child: _BrandPanel(compact: false),
                                ),
                                const SizedBox(width: 64),
                                Expanded(flex: 9, child: Center(child: form)),
                              ],
                            )
                          : Column(
                              children: [
                                const _BrandPanel(compact: true),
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

  Widget _buildFormCard(BuildContext context) {
    return DecoratedBox(
      decoration: _panel,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(26, 24, 26, 26),
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.mintDeep,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.mint.withValues(alpha: 0.35),
                      ),
                    ),
                    child: const Icon(
                      Icons.lan_outlined,
                      size: 20,
                      color: AppColors.mint,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '连接 NAS',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'SMB 直连，不映射盘符 · 凭据只保存在本机',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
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
              const SizedBox(height: 14),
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
              const SizedBox(height: 14),
              TextFormField(
                controller: _username,
                textInputAction: TextInputAction.next,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: '用户名（匿名访问可留空）',
                  prefixIcon: Icon(Icons.person_outline),
                ),
              ),
              const SizedBox(height: 14),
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
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => setState(() => _remember = !_remember),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 22,
                        height: 22,
                        child: Checkbox(
                          value: _remember,
                          onChanged: (v) =>
                              setState(() => _remember = v ?? true),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '记住连接',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                      Text(
                        '密码仅本地混淆保存',
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ],
                  ),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.danger.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(AppRadius.small),
                    border: Border.all(
                      color: AppColors.danger.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.error_outline,
                        size: 18,
                        color: AppColors.danger,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _error!,
                          style: const TextStyle(
                            color: AppColors.danger,
                            fontSize: 12,
                            height: 1.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _busy ? null : () => _connect(remember: true),
                icon: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Color(0xFF04221C),
                        ),
                      )
                    : const Icon(Icons.arrow_forward, size: 18),
                label: Text(_busy ? '正在连接…' : '连接并选择录像目录'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRecentCard(BuildContext context) {
    final recent = widget.controller.recentConnections;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.panel.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(AppRadius.large),
        border: Border.all(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 4),
              child: Row(
                children: [
                  Text('最近连接', style: Theme.of(context).textTheme.titleMedium),
                  const Spacer(),
                  Text(
                    '${recent.length}',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
              ),
            ),
            for (final connection in recent)
              Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: _busy
                      ? null
                      : () {
                          _fillConnection(connection);
                          _connect(saved: connection, remember: true);
                        },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 9,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: AppColors.bgSoft,
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: const Icon(
                            Icons.history,
                            size: 16,
                            color: AppColors.muted,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                connection.displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.text,
                                ),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                connection.username.isEmpty
                                    ? '匿名访问'
                                    : connection.username,
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: '删除这条记录',
                          visualDensity: VisualDensity.compact,
                          onPressed: _busy
                              ? null
                              : () => widget.controller.removeConnection(
                                  connection.server,
                                  connection.share,
                                ),
                          icon: const Icon(Icons.close, size: 16),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LoginBackdrop extends StatelessWidget {
  const _LoginBackdrop();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF0E1A20), AppColors.bg, Color(0xFF080B0F)],
        stops: [0, 0.55, 1],
      ),
    ),
    child: Stack(
      children: [
        Positioned(
          top: -180,
          left: -140,
          child: _Glow(color: AppColors.mint, size: 460),
        ),
        Positioned(
          bottom: -220,
          right: -120,
          child: _Glow(color: AppColors.amber, size: 420),
        ),
      ],
    ),
  );
}

class _Glow extends StatelessWidget {
  const _Glow({required this.color, required this.size});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color.withValues(alpha: 0.10), color.withValues(alpha: 0)],
        ),
      ),
    ),
  );
}

class _BrandPanel extends StatelessWidget {
  const _BrandPanel({required this.compact});
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '米家回看',
          style: Theme.of(context).textTheme.headlineMedium
              ?.copyWith(fontSize: compact ? 24 : 30),
        ),
        const SizedBox(height: 3),
        const Text(
          'MiCamReplay PC',
          style: TextStyle(
            fontSize: 11,
            letterSpacing: 2.4,
            color: AppColors.faint,
          ),
        ),
      ],
    );
    final badge = Container(
      width: compact ? 38 : 44,
      height: compact ? 38 : 44,
      decoration: BoxDecoration(
        color: AppColors.mintDeep,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppColors.mint.withValues(alpha: 0.35)),
      ),
      child: Icon(
        Icons.videocam_outlined,
        size: compact ? 20 : 24,
        color: AppColors.mint,
      ),
    );

    if (compact) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [badge, const SizedBox(width: 12), title],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(children: [badge, const SizedBox(width: 14), title]),
        const SizedBox(height: 44),
        Text(
          'NAS 里的每一小时，\n点开就能连着看。',
          style: Theme.of(context).textTheme.headlineLarge
              ?.copyWith(fontSize: 38, height: 1.28),
        ),
        const SizedBox(height: 18),
        const SizedBox(
          width: 420,
          child: Text(
            '不走米家 App，不经过云端。直接读取摄像头写入 NAS 的原始片段，'
            '按日期和小时定位，本地缓存让回看不再重复下载。',
            style: TextStyle(
              fontSize: 13.5,
              height: 1.75,
              color: AppColors.muted,
            ),
          ),
        ),
        const SizedBox(height: 36),
        const _Feature(
          icon: Icons.lan_outlined,
          title: 'SMB 直连',
          detail: '不需要映射网络盘符',
        ),
        const SizedBox(height: 16),
        const _Feature(
          icon: Icons.play_circle_outline,
          title: '整小时连续播放',
          detail: '跨片段无缝衔接，拖动即定位',
        ),
        const SizedBox(height: 16),
        const _Feature(
          icon: Icons.offline_pin_outlined,
          title: '本地缓存',
          detail: '看过的片段不再重复下载',
        ),
        const SizedBox(height: 40),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: AppColors.panel.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: AppColors.border),
          ),
          child: const Text(
            'SMB  ·  HEVC  ·  2K  ·  仅本机',
            style: TextStyle(
              fontSize: 10.5,
              letterSpacing: 1.2,
              color: AppColors.faint,
            ),
          ),
        ),
      ],
    );
  }
}

class _Feature extends StatelessWidget {
  const _Feature({
    required this.icon,
    required this.title,
    required this.detail,
  });
  final IconData icon;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: AppColors.panel,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.border),
        ),
        child: Icon(icon, size: 17, color: AppColors.mint),
      ),
      const SizedBox(width: 12),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: AppColors.text,
            ),
          ),
          const SizedBox(height: 1),
          Text(detail, style: Theme.of(context).textTheme.labelSmall),
        ],
      ),
    ],
  );
}

import 'package:material_ui/material_ui.dart';

import '../app_theme.dart';

/// 登录表单卡片：只负责外观与输入，连接逻辑仍由登录页状态类持有。
class LoginConnectionForm extends StatelessWidget {
  const LoginConnectionForm({
    super.key,
    required this.formKey,
    required this.server,
    required this.share,
    required this.username,
    required this.password,
    required this.serverFocus,
    required this.passwordFocus,
    required this.busy,
    required this.obscure,
    required this.remember,
    required this.error,
    required this.onToggleObscure,
    required this.onToggleRemember,
    required this.onSubmit,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController server;
  final TextEditingController share;
  final TextEditingController username;
  final TextEditingController password;
  final FocusNode serverFocus;
  final FocusNode passwordFocus;
  final bool busy;
  final bool obscure;
  final bool remember;
  final String? error;
  final VoidCallback onToggleObscure;
  final VoidCallback onToggleRemember;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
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
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(26, 24, 26, 26),
      child: Form(
        key: formKey,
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
              controller: server,
              focusNode: serverFocus,
              textInputAction: TextInputAction.next,
              autocorrect: false,
              enabled: !busy,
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
              controller: share,
              textInputAction: TextInputAction.next,
              autocorrect: false,
              enabled: !busy,
              decoration: const InputDecoration(
                labelText: '共享名',
                hintText: 'NAS 上的共享文件夹名',
                prefixIcon: Icon(Icons.folder_shared_outlined),
              ),
              validator: (v) => v == null || v.trim().isEmpty ? '请填写共享名' : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: username,
              textInputAction: TextInputAction.next,
              autocorrect: false,
              enabled: !busy,
              decoration: const InputDecoration(
                labelText: '用户名（匿名访问可留空）',
                prefixIcon: Icon(Icons.person_outline),
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: password,
              focusNode: passwordFocus,
              obscureText: obscure,
              autocorrect: false,
              enableSuggestions: false,
              enabled: !busy,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => onSubmit(),
              decoration: InputDecoration(
                labelText: '密码',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  tooltip: obscure ? '显示密码' : '隐藏密码',
                  onPressed: onToggleObscure,
                  icon: Icon(
                    obscure
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: busy ? null : onToggleRemember,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    SizedBox(
                      width: 22,
                      height: 22,
                      // 勾选交给外层 InkWell 统一处理，避免复选框与整行各切一次状态。
                      child: IgnorePointer(
                        child: Checkbox(
                          value: remember,
                          onChanged: busy ? null : (_) {},
                        ),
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
            if (error != null) ...[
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
                        error!,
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
              onPressed: busy ? null : onSubmit,
              icon: busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Color(0xFF04221C),
                      ),
                    )
                  : const Icon(Icons.arrow_forward, size: 18),
              label: Text(busy ? '正在连接…' : '连接并选择录像目录'),
            ),
          ],
        ),
      ),
    ),
  );
}

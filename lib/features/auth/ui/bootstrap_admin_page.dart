import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:kimi_client/app/theme/kimi_icons.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../hosts/domain/host_import_parser.dart';
import '../data/auth_providers.dart';
import '../domain/auth_error_messages.dart';
import '../domain/auth_models.dart';
import 'auth_form_widgets.dart';

/// 首次初始化管理员页（一次性 bootstrap token）。
class BootstrapAdminPage extends ConsumerStatefulWidget {
  const BootstrapAdminPage({
    super.key,
    this.hostId = 'default',
    this.initialGatewayUrl = '',
    this.sessionManager,
    this.onAuthenticated,
    this.onBack,
    this.readClipboard,
  });

  final String hostId;
  final String initialGatewayUrl;
  final AuthSessionManager? sessionManager;
  final ValueChanged<AuthSessionData>? onAuthenticated;
  final VoidCallback? onBack;
  final Future<String?> Function()? readClipboard;

  @override
  ConsumerState<BootstrapAdminPage> createState() => _BootstrapAdminPageState();
}

class _BootstrapAdminPageState extends ConsumerState<BootstrapAdminPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _gatewayController;
  final TextEditingController _tokenController = TextEditingController();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();

  bool _obscureToken = true;
  bool _obscurePassword = true;
  bool _inFlight = false;
  bool _submitting = false;
  String? _errorMessage;

  AuthSessionManager get _manager =>
      widget.sessionManager ?? ref.read(authSessionManagerProvider);

  @override
  void initState() {
    super.initState();
    _gatewayController = TextEditingController(text: widget.initialGatewayUrl);
  }

  @override
  void dispose() {
    _gatewayController.dispose();
    _tokenController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _pasteToken() async {
    final reader = widget.readClipboard ?? _readClipboardDefault;
    String? text;
    try {
      text = await reader();
    } catch (_) {
      text = null;
    }
    if (!mounted) return;
    if (text == null || text.trim().isEmpty) {
      setState(() => _errorMessage = '剪贴板中没有可粘贴的内容');
      return;
    }
    setState(() {
      _tokenController.text = text!.trim();
      _errorMessage = null;
    });
  }

  Future<String?> _readClipboardDefault() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    return data?.text;
  }

  Future<void> _submit() async {
    if (_inFlight) return;
    final form = _formKey.currentState;
    if (form == null || !form.validate()) return;
    _inFlight = true;
    if (mounted) {
      setState(() {
        _submitting = true;
        _errorMessage = null;
      });
    }
    try {
      final rawUrl = _gatewayController.text.trim();
      final baseUrl = rawUrl.isEmpty ? '' : normalizeBaseUrl(rawUrl);
      final session = await _manager.bootstrap(
        hostId: widget.hostId,
        baseUrl: baseUrl,
        token: _tokenController.text.trim(),
        username: _usernameController.text.trim(),
        password: _passwordController.text,
      );
      if (!mounted) return;
      // 初始化成功后立即清掉输入框中的一次性 token，且绝不展示到 UI。
      _tokenController.clear();
      widget.onAuthenticated?.call(session);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = friendlyAuthError(
          error,
          unauthorizedMessage: 'bootstrap token 无效或已失效',
        );
      });
    } finally {
      _inFlight = false;
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    return AuthPageShell(
      onBack: widget.onBack ?? () => Navigator.of(context).maybePop(),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AuthBrandHeader(
              title: '初始化管理员',
              subtitle: '该网关尚未初始化管理员。请输入服务器上的 bootstrap token 并创建首个管理员账号。',
              icon: KimiIcons.shieldCheck,
            ),
            SizedBox(height: tokens.space6),
            const AuthFieldLabel('网关地址'),
            TextFormField(
              key: const ValueKey('bootstrap-gateway-url-field'),
              controller: _gatewayController,
              keyboardType: TextInputType.url,
              autocorrect: false,
              decoration: const InputDecoration(
                hintText: 'http://192.168.31.47:18800',
                prefixIcon: Icon(KimiIcons.globe, size: 18),
              ),
              validator: (value) {
                final text = (value ?? '').trim();
                if (text.isEmpty) return null;
                try {
                  normalizeBaseUrl(text);
                  return null;
                } on FormatException catch (error) {
                  return error.message;
                }
              },
            ),
            SizedBox(height: tokens.space4),
            const AuthFieldLabel('Bootstrap Token'),
            TextFormField(
              key: const ValueKey('bootstrap-token-field'),
              controller: _tokenController,
              obscureText: _obscureToken,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                hintText: '从服务器数据目录 bootstrap_token 文件读取',
                prefixIcon: const Icon(KimiIcons.keyRound, size: 18),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      key: const ValueKey('bootstrap-token-paste-button'),
                      tooltip: '从剪贴板粘贴',
                      onPressed: _pasteToken,
                      icon: const Icon(KimiIcons.clipboard, size: 16),
                    ),
                    IconButton(
                      key: const ValueKey('bootstrap-token-visibility-toggle'),
                      tooltip: _obscureToken ? '显示 token' : '隐藏 token',
                      onPressed: () =>
                          setState(() => _obscureToken = !_obscureToken),
                      icon: Icon(
                        _obscureToken ? KimiIcons.eye : KimiIcons.eyeOff,
                        size: 18,
                      ),
                    ),
                  ],
                ),
              ),
              validator: (value) {
                if ((value ?? '').trim().isEmpty) return '请输入 bootstrap token';
                return null;
              },
            ),
            SizedBox(height: tokens.space4),
            const AuthFieldLabel('管理员用户名'),
            TextFormField(
              key: const ValueKey('bootstrap-username-field'),
              controller: _usernameController,
              autocorrect: false,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                hintText: '例如：admin',
                prefixIcon: Icon(KimiIcons.user, size: 18),
              ),
              validator: (value) {
                if ((value ?? '').trim().isEmpty) return '请输入管理员用户名';
                return null;
              },
            ),
            SizedBox(height: tokens.space4),
            const AuthFieldLabel('密码（至少 8 位）'),
            TextFormField(
              key: const ValueKey('bootstrap-password-field'),
              controller: _passwordController,
              obscureText: _obscurePassword,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                hintText: '至少 8 位',
                prefixIcon: const Icon(KimiIcons.lock, size: 18),
                suffixIcon: IconButton(
                  key: const ValueKey('bootstrap-password-visibility-toggle'),
                  tooltip: _obscurePassword ? '显示密码' : '隐藏密码',
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                  icon: Icon(
                    _obscurePassword ? KimiIcons.eye : KimiIcons.eyeOff,
                    size: 18,
                  ),
                ),
              ),
              validator: (value) {
                final text = value ?? '';
                if (text.isEmpty) return '请输入密码';
                if (text.length < 8) return '密码至少需要 8 位';
                return null;
              },
            ),
            SizedBox(height: tokens.space4),
            const AuthFieldLabel('确认密码'),
            TextFormField(
              key: const ValueKey('bootstrap-confirm-password-field'),
              controller: _confirmController,
              obscureText: _obscurePassword,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              decoration: const InputDecoration(
                hintText: '再次输入密码',
                prefixIcon: Icon(KimiIcons.lock, size: 18),
              ),
              validator: (value) {
                if ((value ?? '').isEmpty) return '请再次输入密码';
                if (value != _passwordController.text) {
                  return '两次输入的密码不一致';
                }
                return null;
              },
            ),
            SizedBox(height: tokens.space4),
            if (_errorMessage != null) ...[
              AuthErrorBanner(
                message: _errorMessage!,
                textKey: const ValueKey('bootstrap-error-text'),
              ),
              SizedBox(height: tokens.space3),
            ],
            AuthSubmitButton(
              buttonKey: const ValueKey('bootstrap-submit-button'),
              label: '完成初始化',
              loadingLabel: '初始化中…',
              loading: _submitting,
              onPressed: _submitting ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }
}

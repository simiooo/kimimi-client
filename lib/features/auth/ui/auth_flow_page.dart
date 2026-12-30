import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:kimi_client/app/theme/kimi_icons.dart';

import '../../../app/theme/kimi_theme.dart';
import '../../../app/ui/kimimi_ui_kit.dart';
import '../../../core/api/host_api_client.dart';
import '../../../core/api/retry_policy.dart';
import '../../../l10n/l10n.dart';
import '../../hosts/domain/address_autofill.dart';
import '../data/auth_api.dart';
import '../data/auth_session_manager.dart';
import '../domain/auth_models.dart';
import 'auth_form_widgets.dart';
import 'bootstrap_admin_page.dart';
import 'invite_register_page.dart';
import 'login_page.dart';

/// 统一认证页的三个分段：登录 / 初始化 / 邀请。
enum AuthFlowTab {
  login('login'),
  bootstrap('bootstrap'),
  invite('invite');

  const AuthFlowTab(this.value);

  final String value;

  static AuthFlowTab? fromValue(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    for (final tab in values) {
      if (tab.value == normalized) return tab;
    }
    return null;
  }
}

/// 统一认证入口：单页分段切换「登录 / 初始化 / 邀请」。
///
/// 首次初始化通过公开接口 `GET /api/v1/auth/bootstrap-status` 自动探测，
/// 不再让用户在多条登录分支之间跳转。
class AuthFlowPage extends ConsumerStatefulWidget {
  const AuthFlowPage({
    super.key,
    this.hostId = 'default',
    this.initialGatewayUrl = '',
    this.initialTab,
    this.initialInviteCodeOrLink = '',
    this.initialBootstrapToken = '',
    this.sessionManager,
    this.needsBootstrapLoader,
    this.onAuthenticated,
    this.onBack,
    this.onScanCode,
    this.addressProbe,
  });

  final String hostId;
  final String initialGatewayUrl;

  /// `'login' | 'bootstrap' | 'invite'`；为空时按初始参数自动判定。
  final String? initialTab;
  final String initialInviteCodeOrLink;
  final String initialBootstrapToken;
  final AuthSessionManager? sessionManager;

  /// 注入式初始化状态探测；生产默认调用 `GET /api/v1/auth/bootstrap-status`。
  final Future<bool> Function(String baseUrl)? needsBootstrapLoader;
  final ValueChanged<AuthSessionData>? onAuthenticated;
  final VoidCallback? onBack;
  final Future<String?> Function(BuildContext context)? onScanCode;

  /// 地址输入框防抖连通校验（为空时不发起网络探测）。
  final Future<bool> Function(String normalizedBaseUrl)? addressProbe;

  @override
  ConsumerState<AuthFlowPage> createState() => _AuthFlowPageState();
}

class _AuthFlowPageState extends ConsumerState<AuthFlowPage> {
  late AuthFlowTab _tab;
  late String _gatewayUrl;
  late String _inviteCodeOrLink;
  late String _bootstrapToken;
  bool _probing = false;
  bool _userChangedTab = false;
  int _probeSeq = 0;

  @override
  void initState() {
    super.initState();
    _gatewayUrl = widget.initialGatewayUrl.trim();
    _inviteCodeOrLink = widget.initialInviteCodeOrLink.trim();
    _bootstrapToken = widget.initialBootstrapToken.trim();

    final explicit = AuthFlowTab.fromValue(widget.initialTab);
    if (explicit != null) {
      _tab = explicit;
      return;
    }
    if (_inviteCodeOrLink.isNotEmpty) {
      _tab = AuthFlowTab.invite;
      return;
    }
    if (_bootstrapToken.isNotEmpty) {
      _tab = AuthFlowTab.bootstrap;
      return;
    }
    _tab = AuthFlowTab.login;
    final baseUrl = tryNormalizeGatewayAddressInput(_gatewayUrl);
    if (baseUrl != null && baseUrl.isNotEmpty) {
      _probing = true;
      unawaited(_probeInitial(baseUrl));
    }
  }

  @override
  void didUpdateWidget(covariant AuthFlowPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final seedChanged =
        oldWidget.initialTab != widget.initialTab ||
        oldWidget.initialInviteCodeOrLink != widget.initialInviteCodeOrLink ||
        oldWidget.initialBootstrapToken != widget.initialBootstrapToken ||
        oldWidget.initialGatewayUrl != widget.initialGatewayUrl;
    if (!seedChanged) return;
    _probeSeq++;
    _probing = false;
    _userChangedTab = false;
    _gatewayUrl = widget.initialGatewayUrl.trim();
    _inviteCodeOrLink = widget.initialInviteCodeOrLink.trim();
    _bootstrapToken = widget.initialBootstrapToken.trim();
    final explicit = AuthFlowTab.fromValue(widget.initialTab);
    if (explicit != null) {
      _tab = explicit;
      return;
    }
    if (_inviteCodeOrLink.isNotEmpty) {
      _tab = AuthFlowTab.invite;
      return;
    }
    if (_bootstrapToken.isNotEmpty) {
      _tab = AuthFlowTab.bootstrap;
      return;
    }
    _tab = AuthFlowTab.login;
    final baseUrl = tryNormalizeGatewayAddressInput(_gatewayUrl);
    if (baseUrl != null && baseUrl.isNotEmpty) {
      _probing = true;
      unawaited(_probeInitial(baseUrl));
    }
  }

  Future<bool> _defaultNeedsBootstrapLoader(String baseUrl) async {
    final normalized = tryNormalizeGatewayAddressInput(baseUrl);
    if (normalized == null) return false;
    final client = HostApiClient(
      baseUrl: normalized,
      retryConfig: const RetryConfig(maxAttempts: 1),
      connectTimeout: const Duration(seconds: 4),
      receiveTimeout: const Duration(seconds: 4),
    );
    try {
      return await fetchNeedsBootstrapStatus(
        client,
        timeout: const Duration(seconds: 4),
      );
    } catch (_) {
      return false;
    } finally {
      client.close();
    }
  }

  Future<void> _probeInitial(String baseUrl) async {
    final seq = ++_probeSeq;
    final loader = widget.needsBootstrapLoader ?? _defaultNeedsBootstrapLoader;
    bool needsBootstrap = false;
    try {
      needsBootstrap = await loader(baseUrl)
          .timeout(const Duration(seconds: 4), onTimeout: () => false);
    } catch (_) {
      needsBootstrap = false;
    }
    if (!mounted || seq != _probeSeq) return;
    setState(() {
      _probing = false;
      if (!_userChangedTab) {
        _tab = needsBootstrap ? AuthFlowTab.bootstrap : AuthFlowTab.login;
      }
    });
  }

  void _selectTab(AuthFlowTab tab) {
    if (tab == _tab && !_probing) return;
    _probeSeq++;
    setState(() {
      _userChangedTab = true;
      _probing = false;
      _tab = tab;
    });
  }

  String _headerTitle(AppLocalizations l10n) => switch (_tab) {
    AuthFlowTab.login => l10n.authFlowTitleLogin,
    AuthFlowTab.bootstrap => l10n.authFlowTitleBootstrap,
    AuthFlowTab.invite => l10n.authFlowTitleInvite,
  };

  String _headerSubtitle(AppLocalizations l10n) => switch (_tab) {
    AuthFlowTab.login => l10n.authFlowSubtitleLogin,
    AuthFlowTab.bootstrap => l10n.authFlowSubtitleBootstrap,
    AuthFlowTab.invite => l10n.authFlowSubtitleInvite,
  };

  IconData get _headerIcon => switch (_tab) {
    AuthFlowTab.login => KimiIcons.sparkles,
    AuthFlowTab.bootstrap => KimiIcons.shieldCheck,
    AuthFlowTab.invite => KimiIcons.userPlus,
  };

  Widget _buildPanel() {
    if (_probing) {
      return Padding(
        key: const ValueKey('auth-flow-probe-loading'),
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.4),
              ),
              const SizedBox(height: 12),
              Text(
                L10n.of(context).authFlowProbing,
                style: TextStyle(
                  fontSize: KimiTokens.of(context).fontSm,
                  color: KimiTokens.of(context).textTertiary,
                ),
              ),
            ],
          ),
        ),
      );
    }
    switch (_tab) {
      case AuthFlowTab.login:
        return LoginPage(
          key: const ValueKey('auth-flow-login-form'),
          hostId: widget.hostId,
          initialGatewayUrl: _gatewayUrl,
          sessionManager: widget.sessionManager,
          onAuthenticated: widget.onAuthenticated,
          onOpenBootstrap: () => _selectTab(AuthFlowTab.bootstrap),
          onOpenInvite: () => _selectTab(AuthFlowTab.invite),
          embedded: true,
          addressProbe: widget.addressProbe,
          onGatewayUrlChanged: (text) => _gatewayUrl = text,
        );
      case AuthFlowTab.bootstrap:
        return BootstrapAdminPage(
          key: const ValueKey('auth-flow-bootstrap-form'),
          hostId: widget.hostId,
          initialGatewayUrl: _gatewayUrl,
          initialBootstrapToken: _bootstrapToken,
          sessionManager: widget.sessionManager,
          onAuthenticated: widget.onAuthenticated,
          onScanCode: widget.onScanCode,
          embedded: true,
          addressProbe: widget.addressProbe,
          onGatewayUrlChanged: (text) => _gatewayUrl = text,
        );
      case AuthFlowTab.invite:
        return InviteRegisterPage(
          key: const ValueKey('auth-flow-invite-form'),
          hostId: widget.hostId,
          initialInviteLinkOrCode: _inviteCodeOrLink,
          initialGatewayUrl: _gatewayUrl,
          sessionManager: widget.sessionManager,
          onAuthenticated: widget.onAuthenticated,
          embedded: true,
          addressProbe: widget.addressProbe,
          onGatewayUrlChanged: (text) => _gatewayUrl = text,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KimiTokens.of(context);
    final l10n = L10n.of(context);
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return AuthPageShell(
      onBack: widget.onBack,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuthBrandHeader(
            title: _headerTitle(l10n),
            subtitle: _headerSubtitle(l10n),
            icon: _headerIcon,
          ),
          SizedBox(height: tokens.space5),
          SpringSegmented<AuthFlowTab>(
            key: const ValueKey('auth-flow-tabs'),
            selected: _tab,
            compact: true,
            height: 44,
            options: [
              SegmentOption(
                value: AuthFlowTab.login,
                label: l10n.authFlowTabLogin,
                icon: Icons.login_rounded,
              ),
              SegmentOption(
                value: AuthFlowTab.bootstrap,
                label: l10n.authFlowTabBootstrap,
                icon: Icons.admin_panel_settings_outlined,
              ),
              SegmentOption(
                value: AuthFlowTab.invite,
                label: l10n.authFlowTabInvite,
                icon: Icons.person_add_alt_1_outlined,
              ),
            ],
            onChanged: _selectTab,
          ),
          SizedBox(height: tokens.space5),
          AnimatedSwitcher(
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 220),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: KeyedSubtree(
              key: ValueKey('auth-flow-panel-${_tab.value}-$_probing'),
              child: _buildPanel(),
            ),
          ),
        ],
      ),
    );
  }
}

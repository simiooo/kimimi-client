import 'package:kimi_client/l10n/l10n.dart';

class KimiUserInfo {
  const KimiUserInfo({
    required this.userId,
    required this.nickname,
    required this.userLevelName,
    this.avatar,
    this.userLevel = 0,
    this.goodsVersion,
    this.username,
    this.workspaceName,
  });

  final String userId;
  final String nickname;
  final String userLevelName;
  final String? avatar;
  final int userLevel;
  final int? goodsVersion;
  final String? username;
  final String? workspaceName;

  String get displayName {
    if (nickname.trim().isNotEmpty) return nickname.trim();
    if (username != null && username!.trim().isNotEmpty) {
      return username!.trim();
    }
    return userId;
  }

  static KimiUserInfo fromJson(Map<String, dynamic> raw) {
    final num level = raw['userLevel'] is num
        ? raw['userLevel'] as num
        : (raw['user_level'] as num? ?? 0);
    final num? goods =
        raw['goodsVersion'] as num? ?? raw['goods_version'] as num?;
    return KimiUserInfo(
      userId: (raw['userId'] ?? raw['user_id'] ?? '').toString(),
      nickname: (raw['nickname'] ?? '').toString(),
      userLevelName: (raw['userLevelName'] ?? raw['user_level_name'] ?? '')
          .toString(),
      avatar: (raw['avatar'])?.toString(),
      userLevel: level.toInt(),
      goodsVersion: goods?.toInt(),
      username: raw['username']?.toString(),
      workspaceName: (raw['workspaceName'] ?? raw['workspace_name'])
          ?.toString(),
    );
  }
}

class KimiUserInfoResult {
  const KimiUserInfoResult({
    required this.ok,
    this.userInfo,
    this.message,
    this.status,
  });

  final bool ok;
  final KimiUserInfo? userInfo;
  final String? message;
  final int? status;

  bool get isSignedOut =>
      !ok && (status == 401 || status == 403 || status == null);

  static KimiUserInfoResult fromJson(Map<String, dynamic> raw) {
    if (raw['kind'] == 'ok' && raw['userInfo'] is Map) {
      return KimiUserInfoResult(
        ok: true,
        userInfo: KimiUserInfo.fromJson(
          Map<String, dynamic>.from(raw['userInfo'] as Map),
        ),
      );
    }
    final ui = raw['userInfo'];
    if (ui is Map) {
      return KimiUserInfoResult(
        ok: true,
        userInfo: KimiUserInfo.fromJson(Map<String, dynamic>.from(ui)),
      );
    }
    return KimiUserInfoResult(
      ok: false,
      message: raw['message']?.toString(),
      status: (raw['status'] as num?)?.toInt(),
    );
  }
}

class QuotaEntry {
  const QuotaEntry({required this.usedRatio, this.resetAt});

  final double usedRatio;
  final String? resetAt;

  static QuotaEntry fromJson(Map<String, dynamic> raw) {
    return QuotaEntry(
      usedRatio:
          (raw['usedRatio'] as num?)?.toDouble() ??
          (raw['used_ratio'] as num?)?.toDouble() ??
          0,
      resetAt: (raw['resetAt'] ?? raw['reset_at'])?.toString(),
    );
  }
}

class BoosterWallet {
  const BoosterWallet({
    required this.balanceCents,
    required this.monthlyChargeLimitEnabled,
    required this.monthlyChargeLimitCents,
    required this.monthlyUsedCents,
    required this.currency,
  });

  final int balanceCents;
  final bool monthlyChargeLimitEnabled;
  final int monthlyChargeLimitCents;
  final int monthlyUsedCents;
  final String currency;

  static BoosterWallet? fromJson(Object? raw) {
    if (raw is! Map) return null;
    int i(Object? v) => (v as num?)?.toInt() ?? 0;
    return BoosterWallet(
      balanceCents: i(raw['balanceCents'] ?? raw['balance_cents']),
      monthlyChargeLimitEnabled:
          (raw['monthlyChargeLimitEnabled'] ??
              raw['monthly_charge_limit_enabled']) ==
          true,
      monthlyChargeLimitCents: i(
        raw['monthlyChargeLimitCents'] ?? raw['monthly_charge_limit_cents'],
      ),
      monthlyUsedCents: i(raw['monthlyUsedCents'] ?? raw['monthly_used_cents']),
      currency: (raw['currency'] ?? '').toString(),
    );
  }
}

class KimiUsageResult {
  const KimiUsageResult({
    required this.ok,
    this.limit5h,
    this.limit7d,
    this.monthTotal,
    this.monthCode,
    this.extraUsage,
    this.message,
    this.status,
  });

  final bool ok;
  final QuotaEntry? limit5h;
  final QuotaEntry? limit7d;
  final QuotaEntry? monthTotal;
  final QuotaEntry? monthCode;
  final BoosterWallet? extraUsage;
  final String? message;
  final int? status;

  bool get isFreeAccountError => !ok && (status == 402 || status == 403);

  List<({String key, QuotaEntry entry})> get rows {
    return <({String key, QuotaEntry entry})>[
      if (limit5h != null) (key: 'limit5h', entry: limit5h!),
      if (limit7d != null) (key: 'limit7d', entry: limit7d!),
      if (monthTotal != null) (key: 'monthTotal', entry: monthTotal!),
    ];
  }

  ({double kimiRatio, double codeRatio})? get monthlyBreakdown {
    final total = monthTotal;
    if (total == null) return null;
    final code = _clampRatio(monthCode?.usedRatio ?? 0);
    final kimi = _clampRatio(((total.usedRatio - code) * 1e6).round() / 1e6);
    return (kimiRatio: kimi, codeRatio: code);
  }

  static KimiUsageResult fromJson(Map<String, dynamic> raw) {
    if (raw['kind'] != 'ok') {
      return KimiUsageResult(
        ok: false,
        message: raw['message']?.toString(),
        status: (raw['status'] as num?)?.toInt(),
      );
    }
    final quota = raw['quota'];
    if (quota is! Map) return const KimiUsageResult(ok: true);
    final u = quota['usages'];
    final usages = u is Map
        ? Map<String, dynamic>.from(u)
        : const <String, dynamic>{};
    QuotaEntry? entry(String camel, String snake) {
      final v = usages[camel] ?? usages[snake];
      return v is Map
          ? QuotaEntry.fromJson(Map<String, dynamic>.from(v))
          : null;
    }

    return KimiUsageResult(
      ok: true,
      limit5h: entry('limit5h', 'limit_5h'),
      limit7d: entry('limit7d', 'limit_7d'),
      monthTotal: entry('monthTotal', 'limit_month_total'),
      monthCode: entry('monthCode', 'limit_month_code'),
      extraUsage: BoosterWallet.fromJson(
        quota['extraUsage'] ?? quota['extra_usage'],
      ),
    );
  }
}

double _clampRatio(double r) {
  if (r.isNaN || r.isInfinite) return 0;
  return r.clamp(0.0, 1.0);
}

int usagePercent(double ratio) => (_clampRatio(ratio) * 100).round();

String formatKimiMoney(int cents, String currency) {
  final value = (cents / 100).toStringAsFixed(2);
  switch (currency.toUpperCase()) {
    case 'CNY':
      return '¥$value';
    case 'USD':
      return '\$$value';
    default:
      return '$value $currency';
  }
}

/// 官方 `selectMinutePrecisionUnits(keepZeroUnits: true)` 的中英文时长格式。
String formatResetCountdown(
  String resetAtIso,
  DateTime now, {
  required bool isZh,
}) {
  final parsed = DateTime.tryParse(resetAtIso)?.toLocal();
  if (parsed == null) return '';
  final remainingMs =
      parsed.millisecondsSinceEpoch - now.millisecondsSinceEpoch;
  if (remainingMs < 1000) return '';
  final totalSeconds = remainingMs ~/ 1000;
  final days = totalSeconds ~/ 86400;
  final hours = (totalSeconds % 86400) ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  if (isZh) {
    if (days > 0) return '$days 天 $hours 小时 $minutes 分钟';
    if (hours > 0) return '$hours 小时 $minutes 分钟';
    return '$minutes 分钟';
  }
  if (days > 0) return '${days}d ${hours}h ${minutes}m';
  if (hours > 0) return '${hours}h ${minutes}m';
  return '${minutes}m';
}

class QuotaResetCardItem {
  const QuotaResetCardItem({
    required this.id,
    required this.cardName,
    required this.status,
    required this.expiredAt,
    this.usedAt,
  });

  final String id;
  final String cardName;
  final String status;
  final String expiredAt;
  final String? usedAt;

  static QuotaResetCardItem fromJson(Map<String, dynamic> raw) {
    return QuotaResetCardItem(
      id: (raw['id'] ?? '').toString(),
      cardName: (raw['card_name'] ?? raw['cardName'] ?? '').toString(),
      status: (raw['status'] ?? '').toString(),
      expiredAt: (raw['expired_at'] ?? raw['expiredAt'] ?? '').toString(),
      usedAt: (raw['used_at'] ?? raw['usedAt'])?.toString(),
    );
  }
}

class QuotaResetCardsResult {
  const QuotaResetCardsResult({
    required this.ok,
    this.availableCards = const <QuotaResetCardItem>[],
    this.historyCards = const <QuotaResetCardItem>[],
    this.message,
  });

  final bool ok;
  final List<QuotaResetCardItem> availableCards;
  final List<QuotaResetCardItem> historyCards;
  final String? message;

  static QuotaResetCardsResult fromJson(Map<String, dynamic> raw) {
    if (raw['kind'] != 'ok') {
      return QuotaResetCardsResult(
        ok: false,
        message: raw['message']?.toString(),
      );
    }
    List<QuotaResetCardItem> list(Object? v) {
      if (v is! List) return const <QuotaResetCardItem>[];
      return <QuotaResetCardItem>[
        for (final e in v)
          if (e is Map)
            QuotaResetCardItem.fromJson(Map<String, dynamic>.from(e)),
      ];
    }

    return QuotaResetCardsResult(
      ok: true,
      availableCards: list(raw['available_cards'] ?? raw['availableCards']),
      historyCards: list(raw['history_cards'] ?? raw['historyCards']),
    );
  }
}

class QuotaResetUseResult {
  const QuotaResetUseResult({
    required this.ok,
    this.quotaRefreshed = false,
    this.message,
    this.errorCode,
  });

  final bool ok;
  final bool quotaRefreshed;
  final String? message;
  final String? errorCode;

  static QuotaResetUseResult fromJson(Map<String, dynamic> raw) {
    if (raw['kind'] == 'ok') {
      return QuotaResetUseResult(
        ok: true,
        quotaRefreshed:
            (raw['quota_refreshed'] ?? raw['quotaRefreshed']) == true,
      );
    }
    return QuotaResetUseResult(
      ok: false,
      message: raw['message']?.toString(),
      errorCode: (raw['error_code'] ?? raw['errorCode'])?.toString(),
    );
  }
}

class KimiWorkspaceItem {
  const KimiWorkspaceItem({
    required this.key,
    required this.kind,
    this.businessId,
    required this.name,
    required this.current,
    required this.switchable,
    required this.disabled,
  });

  final String key;
  final String kind;
  final String? businessId;
  final String name;
  final bool current;
  final bool switchable;
  final bool disabled;

  static KimiWorkspaceItem fromJson(Map<String, dynamic> raw) {
    return KimiWorkspaceItem(
      key: (raw['key'] ?? '').toString(),
      kind: (raw['kind'] ?? 'personal').toString(),
      businessId: raw['business_id']?.toString(),
      name: (raw['name'] ?? '').toString(),
      current: raw['current'] == true,
      switchable: raw['switchable'] == true,
      disabled: raw['disabled'] == true,
    );
  }

  Map<String, dynamic> toTargetJson() {
    if (kind == 'business' && businessId != null) {
      return <String, dynamic>{'kind': 'business', 'business_id': businessId};
    }
    return const <String, dynamic>{'kind': 'personal'};
  }
}

class OAuthFlowInfo {
  const OAuthFlowInfo({
    required this.flowId,
    required this.provider,
    required this.status,
    this.verificationUri = '',
    this.verificationUriComplete = '',
    this.userCode = '',
    this.expiresInSec = 0,
    this.intervalSec = 5,
    this.expiresAt,
    this.errorMessage,
  });

  final String flowId;
  final String provider;
  final String status;
  final String verificationUri;
  final String verificationUriComplete;
  final String userCode;
  final int expiresInSec;
  final int intervalSec;
  final DateTime? expiresAt;
  final String? errorMessage;

  bool get isPending => status == 'pending';
  bool get isAuthenticated => status == 'authenticated';

  static OAuthFlowInfo? fromJson(Object? raw) {
    if (raw is! Map || raw['flow_id'] == null) return null;
    return OAuthFlowInfo(
      flowId: raw['flow_id'].toString(),
      provider: (raw['provider'] ?? '').toString(),
      status: (raw['status'] ?? 'pending').toString(),
      verificationUri: (raw['verification_uri'] ?? '').toString(),
      verificationUriComplete: (raw['verification_uri_complete'] ?? '')
          .toString(),
      userCode: (raw['user_code'] ?? '').toString(),
      expiresInSec: (raw['expires_in'] as num?)?.toInt() ?? 0,
      intervalSec: (raw['interval'] as num?)?.toInt() ?? 5,
      expiresAt: DateTime.tryParse((raw['expires_at'] ?? '').toString()),
      errorMessage: raw['error_message']?.toString(),
    );
  }
}

String oauthStatusMessage(AppLocalizations l10n, String status) {
  switch (status) {
    case 'expired':
      return l10n.kimiOauthExpired;
    case 'denied':
      return l10n.kimiOauthDenied;
    case 'cancelled':
      return l10n.kimiOauthCancelled;
    default:
      return status;
  }
}

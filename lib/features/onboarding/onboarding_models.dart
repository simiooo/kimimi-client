import 'package:flutter/foundation.dart';

/// 引导流程的三幕步骤。
enum OnboardingStep { intro, capabilities, connect }

/// 用户在最后一幕确认连接时的草稿（仅本地预览，确认前不落库、不发请求）。
@immutable
class OnboardingConnectDraft {
  const OnboardingConnectDraft({
    required this.baseUrl,
    this.nickname,
    this.mode = 'gateway',
    this.isInvite = false,
    this.inviteCode,
    this.bootstrapToken,
    this.accessKey,
  });

  /// 归一化后的接入地址（含 scheme，无尾斜杠）。
  final String baseUrl;

  /// 自定义设备名；为空时展示默认友好名。
  final String? nickname;

  /// `'gateway'`（协同，默认）或 `'direct'`（直连）。
  final String mode;

  /// 是否来自邀请链接 / 邀请码。
  final bool isInvite;
  final String? inviteCode;

  /// 扫码/粘贴初始化链接时暂存的初始化码（无 [onBootstrapLink] 回调时带入认证页）。
  final String? bootstrapToken;

  /// 高级选项里的连接密钥（可选）。
  final String? accessKey;

  @override
  bool operator ==(Object other) {
    return other is OnboardingConnectDraft &&
        other.baseUrl == baseUrl &&
        other.nickname == nickname &&
        other.mode == mode &&
        other.isInvite == isInvite &&
        other.inviteCode == inviteCode &&
        other.bootstrapToken == bootstrapToken &&
        other.accessKey == accessKey;
  }

  @override
  int get hashCode => Object.hash(
    baseUrl,
    nickname,
    mode,
    isInvite,
    inviteCode,
    bootstrapToken,
    accessKey,
  );

  @override
  String toString() =>
      'OnboardingConnectDraft(baseUrl: $baseUrl, mode: $mode, isInvite: $isInvite)';
}

/// 最后一幕确认连接的回调；返回 true 表示连接成功，false 表示失败可重试。
typedef OnboardingConnectCallback = Future<bool> Function(
  OnboardingConnectDraft draft,
);

/// 一步登录回调：完成连接与认证并自行跳转到目标页后返回 `null`；失败返回可展示的用户可读错误文案。
typedef OnboardingLoginCallback = Future<String?> Function(
  OnboardingConnectDraft draft,
  String? username,
  String? password,
);

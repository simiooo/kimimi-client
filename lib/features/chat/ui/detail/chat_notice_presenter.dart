import '../../domain/json_read.dart';

/// 会话一次性 notice 展示去重器。
///
/// 同一签名在 `_shown` 中只展示一次；`_pending` 保证同一帧重复 build 只调度
/// 一次展示。`_shown` 上限 [maxTrackedSignatures] 条，超出时丢弃最旧的一半，
/// 避免长会话页面生命周期内无限增长。
class ChatNoticePresenter {
  static const int maxTrackedSignatures = 512;

  final Set<String> _shown = <String>{};
  final Set<String> _pending = <String>{};

  static String signatureOf(Map<String, dynamic> notice) {
    final id =
        readString(notice['notice_id']) ??
        readString(notice['id']) ??
        readString(notice['code']) ??
        '';
    final ts =
        readString(notice['event_created_at']) ??
        readString(notice['created_at']) ??
        '';
    final title = readString(notice['title']) ?? '';
    final body =
        readString(notice['detail']) ??
        readString(notice['msg']) ??
        readString(notice['message']) ??
        '';
    return '$id|$ts|$title|$body';
  }

  /// 若该 notice 需要调度展示，登记为 pending 并返回签名；否则返回 null。
  String? beginSchedule(Map<String, dynamic>? notice) {
    if (notice == null) return null;
    final signature = signatureOf(notice);
    if (_shown.contains(signature) || _pending.contains(signature)) {
      return null;
    }
    _pending.add(signature);
    return signature;
  }

  /// 页面在展示前卸载：撤销 pending 登记，允许下次进入重新调度。
  void cancelPending(String signature) {
    _pending.remove(signature);
  }

  /// 标记该签名已展示；若此前已展示（或在 pending 期间被重复加入）返回 false。
  bool markPresented(String signature) {
    _pending.remove(signature);
    if (_shown.contains(signature)) return false;
    _remember(signature);
    return true;
  }

  void _remember(String signature) {
    if (_shown.length >= maxTrackedSignatures) {
      final excess = _shown.length - maxTrackedSignatures ~/ 2;
      final oldest = _shown.take(excess).toList(growable: false);
      _shown.removeAll(oldest);
    }
    _shown.add(signature);
  }
}

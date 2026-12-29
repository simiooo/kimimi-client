import 'dart:typed_data';

import 'package:yjs_dart/yjs_dart.dart';

/// 输入框 `Y.Doc` 中五个顶层共享类型的名字。
const Set<String> kComposerSharedKeys = <String>{
  'text',
  'attachment_order',
  'attachments',
  'command_state',
  'meta',
};

const String kComposerTextKey = 'text';
const String kComposerAttachmentOrderKey = 'attachment_order';
const String kComposerAttachmentsKey = 'attachments';
const String kComposerCommandStateKey = 'command_state';
const String kComposerMetaKey = 'meta';

YText composerText(Doc doc) => doc.getText(kComposerTextKey)!;

YArray<String> composerAttachmentOrder(Doc doc) =>
    doc.getArray<String>(kComposerAttachmentOrderKey)!;

YMap<String> composerAttachments(Doc doc) =>
    doc.getMap<String>(kComposerAttachmentsKey)!;

YMap<String> composerCommandState(Doc doc) =>
    doc.getMap<String>(kComposerCommandStateKey)!;

YMap<String> composerMeta(Doc doc) => doc.getMap<String>(kComposerMetaKey)!;

/// 预建全部五个顶层共享类型。
///
/// `yjs_dart` 在 `applyUpdate` 时会把未注册的根类型默认实例化为
/// `YMap<dynamic>`，之后再调用 `getText`/`getArray` 会抛类型转换异常。
/// 因此任何新建本地 `Y.Doc`（冷启动恢复、房间重建、跨设备合并）都必须先调用本函数，
/// 再 `applyUpdate` 快照或远端增量。
Doc createComposerDoc() {
  final doc = Doc();
  doc.getText(kComposerTextKey);
  doc.getArray<String>(kComposerAttachmentOrderKey);
  doc.getMap<String>(kComposerAttachmentsKey);
  doc.getMap<String>(kComposerCommandStateKey);
  doc.getMap<String>(kComposerMetaKey);
  return doc;
}

/// 编码整个文档状态的 V1 全量 update。
Uint8List encodeComposerFullUpdate(Doc doc) => encodeStateAsUpdate(doc);

/// 编码当前文档 state vector。
Uint8List encodeComposerStateVector(Doc doc) => encodeStateVector(doc);

/// 应用远端/持久化 update。
///
/// [origin] 传远端或持久化来源标识（非 local origin），供持久化/同步监听器区分回声。
void applyComposerUpdate(Doc doc, Uint8List update, Object? origin) {
  applyUpdate(doc, update, origin);
}

typedef ComposerUpdateCallback = void Function(
  Uint8List update,
  Object? origin,
);

/// 挂载文档级 `'update'` 监听器，返回幂等取消订阅函数。
///
/// 铁律：`yjs_dart` 发射 `'update'` 时传入 4 个位置实参
/// `[updateBytes, origin, doc, transaction]`，且 `Observable.emit` 会吞掉监听器内异常。
/// 因此监听器必须声明 `(u, origin, [docObj, tr])` 兼容签名，并在内部 `try/catch`；
/// 回调体内禁止 `await`（只做同步入队）。
void Function() attachComposerUpdateListener(
  Doc doc,
  ComposerUpdateCallback onBatchUpdate,
) {
  void listener(
    Uint8List update,
    Object? origin, [
    Object? docObj,
    Object? tr,
  ]) {
    try {
      onBatchUpdate(update, origin);
    } catch (_) {
      // Observable 会吞掉异常，这里必须自行兜底避免中断后续更新派发。
      // 业务侧异常由 onBatchUpdate 内部自行上报；此处静默继续派发后续 update。
    }
  }

  doc.on('update', listener);
  var active = true;
  return () {
    if (!active) return;
    active = false;
    doc.off('update', listener);
  };
}

/// 在单个事务内对 wire 文本做「先删后插」。
///
/// 所有索引均为 UTF-16 code unit（与 Dart `String.length`/`substring` 一致）。
/// 越界索引会自动 clamp；删除长度为 0 时不调用 `delete`，插入为空时不调用 `insert`。
void applyLocalWireTextDiff(
  Doc doc, {
  required int wireStart,
  required int deleteLength,
  required String insertText,
  Object? origin = 'local-composer',
}) {
  final text = composerText(doc);
  final length = text.length;
  final start = wireStart.clamp(0, length);
  final del = deleteLength.clamp(0, length - start);
  doc.transact((tr) {
    if (del > 0) {
      text.delete(start, del);
    }
    if (insertText.isNotEmpty) {
      text.insert(start, insertText);
    }
  }, origin);
}

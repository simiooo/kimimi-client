import 'package:ulid/ulid.dart';

/// 生成新的本地草稿 ULID（点击新建会话时使用，不立即发送 POST /sessions）。
String generateDraftUlid() => Ulid().toString();

/// 生成一次性命令幂等键（会话操作重试时由调用方持复）。
String generateCommandIdempotencyKey() => Ulid().toString();

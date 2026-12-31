import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/chat/ui/chat_markdown_image.dart';

void main() {
  test('ChatImageCache 按字节上限淘汰最久未用条目，淘汰后字节统计准确且 evict 同步扣减', () async {
    final cache = ChatImageCache(maxEntries: 10, maxTotalBytes: 1000);
    Uint8List block(int size) => Uint8List(size);

    await cache.fetch('a', () async => block(600));
    await cache.fetch('b', () async => block(600));
    // a + b 超过 1000 字节上限，最早的 a 被淘汰。
    expect(cache.totalCachedBytes, 600);
    expect(await cache.fetch('b', () async => block(100)), hasLength(600));

    // 再次获取 a（之前已被淘汰，会重新调用 loader）。
    var reloadedA = false;
    await cache.fetch('a', () async {
      reloadedA = true;
      return block(400);
    });
    expect(reloadedA, isTrue);
    expect(cache.totalCachedBytes, lessThanOrEqualTo(1000));

    // 大单项自身超过上限时允许缓存它本身但字节统计仍正确，随后 evict 归零。
    final big = Uint8List(2000);
    await cache.fetch('big', () async => big);
    expect(cache.totalCachedBytes, greaterThan(0));
    cache.evict('big');
    expect(cache.totalCachedBytes, 0);
  });
}

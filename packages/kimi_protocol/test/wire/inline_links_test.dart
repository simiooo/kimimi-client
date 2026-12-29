import 'package:kimi_protocol/wire.dart';
import 'package:test/test.dart';

void main() {
  group('parseAttachmentLinks', () {
    test('parses multiple inline attachment links with exact offsets', () {
      const text = '看这个 [截图.png](kimi-code-composer://attachments/att_01) 和 '
          '[报告.pdf](kimi-code-composer://attachments/att_02)';
      final matches = parseAttachmentLinks(text);
      expect(matches, hasLength(2));

      expect(matches[0].attId, 'att_01');
      expect(matches[0].name, '截图.png');
      expect(matches[0].kind, AttachmentKind.file);
      expect(
        text.substring(matches[0].wireStart, matches[0].wireEnd),
        '[截图.png](kimi-code-composer://attachments/att_01)',
      );

      expect(matches[1].attId, 'att_02');
      expect(matches[1].name, '报告.pdf');
      expect(matches[1].kind, AttachmentKind.file);
      expect(
        text.substring(matches[1].wireStart, matches[1].wireEnd),
        '[报告.pdf](kimi-code-composer://attachments/att_02)',
      );
      expect(matches[0].wireEnd, lessThan(matches[1].wireStart));
    });

    test('infers folder kind from trailing slash and honors kind resolver', () {
      const text = '[src/](kimi-code-composer://attachments/att_dir) '
          '[pic](kimi-code-composer://attachments/att_img)';
      final matches = parseAttachmentLinks(
        text,
        attachmentKindFor: (attId) =>
            attId == 'att_img' ? AttachmentKind.image : null,
      );
      expect(matches, hasLength(2));
      expect(matches[0].kind, AttachmentKind.folder);
      expect(matches[1].kind, AttachmentKind.image);
    });

    test('unescapes tricky attachment display names', () {
      const attrs = AttachmentAttrs(
        attId: 'att_01',
        name: 'a]b [c] 100% & <x>.txt',
        kind: AttachmentKind.file,
      );
      final wire = serializeAttachment(attrs);
      final match = parseAttachmentLinks(wire).single;
      expect(match.name, attrs.name);
      expect(match.attId, 'att_01');
      expect(match.wireEnd, wire.length);
    });

    test('ignores image links, mentions, plain links and malformed tokens', () {
      const text = '![img](kimi-code-composer://attachments/att_01) '
          '[file.ts](src/file.ts) '
          '[http](https://example.com) '
          '[broken](kimi-code-composer://attachments/att_02 '
          '[empty](kimi-code-composer://attachments/)';
      expect(parseAttachmentLinks(text), isEmpty);
    });

    test('rejects links with markdown titles/whitespace destinations', () {
      const text = '[doc](kimi-code-composer://attachments/att_01 "title")';
      expect(parseAttachmentLinks(text), isEmpty);
    });

    test('returns empty fast when composer scheme is absent', () {
      expect(parseAttachmentLinks('[a](src/a.ts)'), isEmpty);
      expect(parseAttachmentLinks(''), isEmpty);
    });

    test('does not match across newline boundaries', () {
      const text = '[a\nb](kimi-code-composer://attachments/att_01)';
      expect(parseAttachmentLinks(text), isEmpty);
    });
  });

  group('orderedUniqueAttachmentIds', () {
    test('deduplicates repeated attIds preserving first appearance order', () {
      const text = '[a](kimi-code-composer://attachments/att_02) '
          '[b](kimi-code-composer://attachments/att_01) '
          '[a again](kimi-code-composer://attachments/att_02) '
          '[c](kimi-code-composer://attachments/att_03) '
          '[b again](kimi-code-composer://attachments/att_01)';
      expect(
        orderedUniqueAttachmentIds(text),
        <String>['att_02', 'att_01', 'att_03'],
      );
    });

    test('returns empty for text without attachment links', () {
      expect(orderedUniqueAttachmentIds('plain text'), isEmpty);
      expect(orderedUniqueAttachmentIds('[x](src/x.ts)'), isEmpty);
    });
  });

  group('parseMentionLinks', () {
    test('parses all five mention kinds with correct offsets', () {
      const text = '看 [login.ts](src/auth/login.ts) 和 [auth/](src/auth/) '
          '[review](kimi-code://skill/review?path=skills%2Freview.md) '
          '[会话](kimi-code://sessions/sess_1) '
          '[插件](kimi-code://plugins/p/item)';
      final matches = parseMentionLinks(text);
      expect(matches.map((m) => m.attrs.kind).toList(), <MentionKind>[
        MentionKind.file,
        MentionKind.folder,
        MentionKind.skill,
        MentionKind.session,
        MentionKind.plugin,
      ]);
      expect(matches[0].attrs.name, 'login.ts');
      expect(matches[0].attrs.path, 'src/auth/login.ts');
      expect(matches[1].attrs.name, 'auth/');
      expect(matches[1].attrs.path, 'src/auth/');
      expect(matches[2].attrs.name, 'review');
      expect(matches[2].attrs.path, 'skills/review.md');
      expect(matches[3].attrs.name, '会话');
      expect(matches[3].attrs.path, 'sess_1');
      expect(matches[4].attrs.name, '插件');
      expect(matches[4].attrs.path, 'kimi-code://plugins/p/item');
      for (final match in matches) {
        final slice = text.substring(match.wireStart, match.wireEnd);
        expect(slice, startsWith('['));
        expect(slice, endsWith(')'));
      }
      expect(matches[0].wireStart, text.indexOf('[login.ts]'));
      expect(matches[4].wireEnd, text.length);
    });

    test('skips http links, attachments, image links, quotes and malformed',
        () {
      const text = '[web](https://example.com) '
          '[att](kimi-code-composer://attachments/att_01) '
          '![img](src/a.ts) '
          '[quote](kimi-code-composer://quote/x) '
          '[bad](src/a.ts';
      expect(parseMentionLinks(text), isEmpty);
    });

    test('decodes escaped label and percent-encoded path with line suffix', () {
      final href = '${buildMentionHref(MentionKind.file, 'src/a b(c).ts')}:12';
      final link = encodeMentionLink('a[b].ts', href);
      final match = parseMentionLinks(link).single;
      expect(match.attrs.kind, MentionKind.file);
      expect(match.attrs.name, 'a[b].ts');
      expect(match.attrs.path, 'src/a b(c).ts:12');
      expect(mentionActionPath(match.attrs.path), 'src/a b(c).ts');
      expect(mentionActionLine(match.attrs.path), 12);
    });

    test('supports nested brackets in label and angle destinations', () {
      const text = '[a[b].ts](<src/a b.ts>)';
      final match = parseMentionLinks(text).single;
      expect(match.attrs.name, 'a[b].ts');
      expect(match.attrs.path, 'src/a b.ts');
      expect(match.wireStart, 0);
      expect(match.wireEnd, text.length);
    });

    test('rejects links with titles/whitespace bare destinations', () {
      const text = '[a](src/a.ts "title")';
      expect(parseMentionLinks(text), isEmpty);
    });

    test('handles multiple lines independently', () {
      const text = '第一行 [a.ts](a.ts)\n第二行 [b.ts](b.ts)';
      final matches = parseMentionLinks(text);
      expect(matches, hasLength(2));
      expect(matches[0].attrs.path, 'a.ts');
      expect(matches[1].attrs.path, 'b.ts');
      expect(
        text.substring(matches[1].wireStart, matches[1].wireEnd),
        '[b.ts](b.ts)',
      );
    });
  });

  group('quote-wrapped attachments', () {
    test('parses attachment link inside quote with comment', () {
      const attrs = AttachmentAttrs(
        attId: 'att_09',
        name: 'diagram.png',
        kind: AttachmentKind.image,
        comment: '看这里',
      );
      final wire = serializeAttachment(attrs);
      final match = parseAttachmentLinks(
        wire,
        attachmentKindFor: (attId) =>
            attId == 'att_09' ? AttachmentKind.image : null,
      ).single;
      expect(match.attId, 'att_09');
      expect(match.name, 'diagram.png');
      expect(match.kind, AttachmentKind.image);
      expect(match.comment, '看这里');
      expect(match.wireStart, 0);
      expect(match.wireEnd, wire.length);
    });

    test('rejects quote whose inner text has more than one link or extra text',
        () {
      final innerText = '前言 [a](kimi-code-composer://attachments/att_01) 后缀';
      final quote = serializeQuote(
        QuoteAttrs(text: innerText, comment: 'c'),
      );
      expect(parseAttachmentLinks(quote), isEmpty);
    });

    test('rejects quote with source set', () {
      final inner = '[a](kimi-code-composer://attachments/att_01)';
      final quote = serializeQuote(
        QuoteAttrs(text: inner, comment: 'c', source: 'src/x.md'),
      );
      expect(parseAttachmentLinks(quote), isEmpty);
    });
  });
}

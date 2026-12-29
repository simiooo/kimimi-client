import 'package:kimi_protocol/wire.dart';
import 'package:test/test.dart';

void main() {
  group('classifyMentionHref', () {
    test('classifies file and folder paths', () {
      expect(classifyMentionHref('src/auth/login.ts'), MentionKind.file);
      expect(classifyMentionHref('src/auth/'), MentionKind.folder);
      expect(classifyMentionHref(r'src\auth\\'), MentionKind.folder);
      expect(classifyMentionHref('src/auth%5c'), MentionKind.folder);
      expect(classifyMentionHref('src/auth%5C'), MentionKind.folder);
      expect(classifyMentionHref('src/auth/模块/'), MentionKind.folder);
      expect(classifyMentionHref('README.md'), MentionKind.file);
    });

    test('accepts Windows drive paths but rejects generic URI schemes', () {
      expect(classifyMentionHref('C:/Users/me/a.ts'), MentionKind.file);
      expect(classifyMentionHref(r'C:\Users\me\a.ts'), MentionKind.file);
      expect(classifyMentionHref('C:%5cUsers'), MentionKind.file);
      expect(classifyMentionHref('C:foo'), isNull);
      expect(classifyMentionHref('https://example.com/a'), isNull);
      expect(classifyMentionHref('http://example.com/a/'), isNull);
      expect(classifyMentionHref('mailto:a@b.com'), isNull);
    });

    test('accepts bare file line suffixes', () {
      expect(classifyMentionHref('foo.ts:12'), MentionKind.file);
      expect(classifyMentionHref('README.md:3'), MentionKind.file);
      expect(classifyMentionHref('Makefile:12'), MentionKind.file);
      expect(classifyMentionHref('Dockerfile:99'), MentionKind.file);
      expect(classifyMentionHref('foo.ts:abc'), isNull);
    });

    test('rejects anchors, queries, protocol-relative and empty hrefs', () {
      expect(classifyMentionHref(''), isNull);
      expect(classifyMentionHref('#anchor'), isNull);
      expect(classifyMentionHref('?q=1'), isNull);
      expect(classifyMentionHref('//server/share'), isNull);
    });

    test('classifies skill/session/plugin links', () {
      expect(
          classifyMentionHref('kimi-code://skill/review'), MentionKind.skill);
      expect(
        classifyMentionHref('kimi-code://skill/review?path=skills%2Freview.md'),
        MentionKind.skill,
      );
      expect(classifyMentionHref('kimi-code://skill/'), isNull);
      expect(
        classifyMentionHref('kimi-code://sessions/sess_123'),
        MentionKind.session,
      );
      expect(
        classifyMentionHref('kimi-code://session/foo/sess_legacy'),
        MentionKind.session,
      );
      expect(classifyMentionHref('kimi-code://session/sess_single'), isNull);
      expect(classifyMentionHref('kimi-code://sessions/'), isNull);
      expect(
        classifyMentionHref('kimi-code://sessions/sess_123?x=1'),
        isNull,
      );
      expect(
        classifyMentionHref('kimi-code://plugins/my-plugin/panel'),
        MentionKind.plugin,
      );
      expect(
        classifyMentionHref('kimi-code-canary://plugins/p/item'),
        MentionKind.plugin,
      );
      expect(classifyMentionHref('kimi-code://plugins/foo'), isNull);
    });
  });

  group('mentionActionPath / line / suffix', () {
    test('strips line suffixes and query fragments', () {
      expect(mentionActionPath('src/a.ts:12'), 'src/a.ts');
      expect(mentionActionPath('src/a.ts#L12'), 'src/a.ts');
      expect(mentionActionPath('src/a.ts:12#L99'), 'src/a.ts');
      expect(mentionActionPath('src/a.ts?foo=1'), 'src/a.ts');
      expect(mentionActionPath('src/a.ts'), 'src/a.ts');
      expect(mentionActionPath('src/a.ts:0'), 'src/a.ts');
      expect(mentionActionPath('#L12'), '#L12');
    });

    test('parses colon and hash line numbers', () {
      expect(mentionActionLine('src/a.ts:12'), 12);
      expect(mentionActionLine('src/a.ts#L12'), 12);
      expect(mentionActionLine('src/a.ts#12'), 12);
      expect(mentionActionLine('src/a.ts:12?x=1'), 12);
      expect(mentionActionLine('src/a.ts:12#L99'), 12);
      expect(mentionActionLine('src/a.ts'), isNull);
      expect(mentionActionLine('src/a.ts:0'), isNull);
      expect(mentionActionLine('src/a.ts:abc'), isNull);
      expect(mentionActionLine('index.html#L12'), isNull);
      expect(mentionActionLine('#L12'), isNull);
      expect(mentionActionLine('src/a.ts#L12?x'), isNull);
    });

    test('extracts action suffix', () {
      expect(mentionActionSuffix('src/a.ts:12?x=1'), '?x=1');
      expect(mentionActionSuffix('src/a.ts#L12'), '#L12');
      expect(mentionActionSuffix('src/a.ts'), '');
      expect(mentionActionSuffix('#L12'), '');
    });
  });

  group('skill / session decoding', () {
    test('decodeSkillMention parses name and optional path query', () {
      expect(
        decodeSkillMention('kimi-code://skill/review'),
        const SkillMention(name: 'review', path: ''),
      );
      expect(
        decodeSkillMention(
          'kimi-code://skill/security-check?path=skills%2Fsecurity%2Fcheck.md',
        ),
        const SkillMention(
          name: 'security-check',
          path: 'skills/security/check.md',
        ),
      );
      expect(
        decodeSkillMention('kimi-code://skill/%E4%BB%A3%E7%A0%81?path=a%20b'),
        const SkillMention(name: '代码', path: 'a b'),
      );
      expect(
        decodeSkillMention('kimi-code://skill/review?path=a+b'),
        const SkillMention(name: 'review', path: 'a b'),
      );
      expect(decodeSkillName('kimi-code://skill/review?path=x'), 'review');
    });

    test('decodeSessionMention validates session ids and legacy form', () {
      expect(
        decodeSessionMention('kimi-code://sessions/sess_123'),
        'sess_123',
      );
      expect(
        decodeSessionMention('kimi-code://sessions/sess%5F123'),
        'sess_123',
      );
      expect(decodeSessionMention('kimi-code://sessions/'), isNull);
      expect(decodeSessionMention('kimi-code://sessions/a/b'), isNull);
      expect(decodeSessionMention('kimi-code://sessions/a?x=1'), isNull);
      expect(decodeSessionMention('kimi-code://sessions/a%2Fb'), isNull);
      expect(decodeSessionMention('kimi-code://sessions/a#x'), isNull);
      expect(
        decodeSessionMention('kimi-code://session/scope/id1'),
        'id1',
      );
      expect(decodeSessionMention('kimi-code://session/id1'), isNull);
      expect(decodeSessionMention('kimi-code://session/a/b/c'), isNull);
    });

    test('sessionIdFromMentionPath mirrors legacy path helper', () {
      expect(sessionIdFromMentionPath('sess_123'), 'sess_123');
      expect(sessionIdFromMentionPath('scope/id1'), 'id1');
      expect(sessionIdFromMentionPath('a/b/c'), 'a/b/c');
    });
  });

  group('serializeMention / buildMentionHref / encodeMentionLink', () {
    test(
        'buildMentionHref round-trips through classifyMentionHref for all kinds',
        () {
      final cases = <({MentionKind kind, String target, String? path})>[
        (kind: MentionKind.file, target: 'src/auth/login.ts', path: null),
        (kind: MentionKind.file, target: 'src/a b(c).ts', path: null),
        (kind: MentionKind.folder, target: 'src/auth', path: null),
        (kind: MentionKind.folder, target: 'src/中文', path: null),
        (kind: MentionKind.skill, target: 'review', path: 'skills/review.md'),
        (kind: MentionKind.skill, target: '代码审查', path: null),
        (kind: MentionKind.session, target: 'sess_123', path: null),
        (kind: MentionKind.plugin, target: 'my-plugin/panel', path: null),
        (
          kind: MentionKind.plugin,
          target: 'kimi-code-canary://plugins/p/item',
          path: null,
        ),
      ];
      for (final c in cases) {
        final href = buildMentionHref(c.kind, c.target, path: c.path);
        expect(
          classifyMentionHref(href),
          c.kind,
          reason: 'kind ${c.kind} target ${c.target} href $href',
        );
        final link = encodeMentionLink('标签', href);
        final matches = parseMentionLinks(link);
        expect(matches, hasLength(1), reason: 'link $link');
        expect(matches.single.attrs.kind, c.kind);
        if (c.kind == MentionKind.skill) {
          expect(matches.single.attrs.name, decodeSkillName(href));
        } else {
          expect(matches.single.attrs.name, '标签');
        }
        expect(matches.single.wireStart, 0);
        expect(matches.single.wireEnd, link.length);
      }
    });

    test('serializeMention file/folder/label escaping round-trips', () {
      final fileLink = serializeMention(
        const MentionAttrs(
          kind: MentionKind.file,
          name: 'login.ts',
          path: 'src/auth/login.ts',
        ),
      );
      expect(fileLink, '[login.ts](src/auth/login.ts)');

      final folderLink = serializeMention(
        const MentionAttrs(
          kind: MentionKind.folder,
          name: 'auth 模块',
          path: 'src/auth',
        ),
      );
      expect(folderLink, '[auth 模块](src/auth/)');
      final folderMatch = parseMentionLinks(folderLink).single;
      expect(folderMatch.attrs.kind, MentionKind.folder);
      expect(folderMatch.attrs.path, 'src/auth/');

      const trickyName = 'a[b]%&<>\\\n.txt';
      final tricky = serializeMention(
        const MentionAttrs(
          kind: MentionKind.file,
          name: trickyName,
          path: 'src/a b(c).ts',
        ),
      );
      final match = parseMentionLinks(tricky).single;
      expect(match.attrs.name, trickyName);
      expect(match.attrs.path, 'src/a b(c).ts');
    });

    test('serializeMention skill/session/plugin forms', () {
      final skill = serializeMention(
        const MentionAttrs(
          kind: MentionKind.skill,
          name: '代码审查',
          path: 'skills/代码 review.md',
        ),
      );
      expect(skill, startsWith('[代码审查](kimi-code://skill/'));
      final skillMatch = parseMentionLinks(skill).single;
      expect(skillMatch.attrs.kind, MentionKind.skill);
      expect(skillMatch.attrs.name, '代码审查');
      expect(skillMatch.attrs.path, 'skills/代码 review.md');

      final session = serializeMention(
        const MentionAttrs(
          kind: MentionKind.session,
          name: '会话标题',
          path: 'sess_abc',
        ),
      );
      expect(session, '[会话标题](kimi-code://sessions/sess_abc)');
      final sessionMatch = parseMentionLinks(session).single;
      expect(sessionMatch.attrs.kind, MentionKind.session);
      expect(sessionMatch.attrs.name, '会话标题');
      expect(sessionMatch.attrs.path, 'sess_abc');

      final plugin = serializeMention(
        const MentionAttrs(
          kind: MentionKind.plugin,
          name: '插件',
          path: 'my-plugin/panel',
        ),
      );
      expect(plugin, '[插件](kimi-code://plugins/my-plugin/panel)');
      final pluginMatch = parseMentionLinks(plugin).single;
      expect(pluginMatch.attrs.kind, MentionKind.plugin);
      expect(pluginMatch.attrs.path, 'kimi-code://plugins/my-plugin/panel');
    });

    test('serializeMention rawDest supports angle-wrapped destinations', () {
      final link = serializeMention(
        const MentionAttrs(
          kind: MentionKind.file,
          name: 'x',
          path: '',
          rawDest: 'src/a b.ts',
        ),
      );
      expect(link, '[x](<src/a b.ts>)');
      final match = parseMentionLinks(link).single;
      expect(match.attrs.kind, MentionKind.file);
      expect(match.attrs.path, 'src/a b.ts');
    });

    test('encodeMentionLink escapes label with brackets', () {
      final link = encodeMentionLink('a[b]', 'src/a.ts');
      expect(link, r'[a\[b\]](src/a.ts)');
      final match = parseMentionLinks(link).single;
      expect(match.attrs.name, 'a[b]');
      expect(match.attrs.path, 'src/a.ts');
    });
  });

  group('link codec', () {
    test('encodeWireComponent preserves unreserved and non-ASCII, encodes rest',
        () {
      expect(encodeWireComponent('abcXYZ019-._~'), 'abcXYZ019-._~');
      expect(encodeWireComponent('中文'), '中文');
      expect(encodeWireComponent('a b/c'), 'a%20b%2Fc');
      expect(encodeWireComponent('100%'), '100%25');
      expect(encodeWireComponent('(x)[y]'), '%28x%29%5By%5D');
      expect(encodeWireComponent('😀'), '😀');
    });

    test('escapeLinkDest encodes path segments and keeps drive/root prefixes',
        () {
      expect(escapeLinkDest('src/a b.ts'), 'src/a%20b.ts');
      expect(escapeLinkDest('src/auth/'), 'src/auth/');
      expect(escapeLinkDest('C:/Users/a.ts'), 'C:/Users/a.ts');
      expect(escapeLinkDest('//server/share'), '/%2Fserver/share');
    });

    test('escapeLinkText and unescapeLinkText round-trip reserved characters',
        () {
      const raw = '100% & <tag> [x] \\ \n \r %0A';
      final escaped = escapeLinkText(raw);
      expect(escaped, '100%25 %26 %3Ctag%3E \\[x\\] \\\\ %0A %0D %250A');
      expect(unescapeLinkText(escaped), raw);
      expect(unescapeRenderedLinkText('a%0Ab%26c%3Cd%3E%25'), 'a\nb&c<d>%');
    });

    test('unescapeLinkDest handles angle and non-angle escapes', () {
      expect(unescapeLinkDest(r'a\(b\)', false), 'a(b)');
      expect(unescapeLinkDest(r'a\\(b', false), r'a\(b');
      expect(unescapeLinkDest(r'a\<b\>', true), 'a<b>');
      expect(unescapeLinkDest('a%20b%28c%29', false), 'a b(c)');
    });

    test(
        'decodeURIComponentOrRaw decodes valid escapes and keeps malformed raw',
        () {
      expect(decodeURIComponentOrRaw('a%20b'), 'a b');
      expect(decodeURIComponentOrRaw('%E4%B8%AD%E6%96%87'), '中文');
      expect(decodeURIComponentOrRaw('100%'), '100%');
      expect(decodeURIComponentOrRaw('%ZZ'), '%ZZ');
    });
  });

  group('plugin deep links', () {
    test('parses valid plugin deep links including query and canary', () {
      final parsed = parsePluginDeepLink(
        'kimi-code://plugins/my-plugin/items/page?x=1&name=hi',
      );
      expect(parsed, isNotNull);
      expect(parsed!.pluginId, 'my-plugin');
      expect(parsed.itemId, 'items/page');
      expect(parsed.path, '/items/page');
      expect(parsed.query, <String, String>{'x': '1', 'name': 'hi'});

      final canary = parsePluginDeepLink('kimi-code-canary://plugins/p/item');
      expect(canary, isNotNull);
      expect(canary!.pluginId, 'p');
      expect(canary.itemId, 'item');

      expect(
        decodePluginMention('kimi-code://plugins/my-plugin/panel'),
        'kimi-code://plugins/my-plugin/panel',
      );
      expect(
        decodePluginMention('kimi-code-canary://plugins/p/item'),
        'kimi-code-canary://plugins/p/item',
      );
      expect(decodePluginMention('kimi-code://plugins/foo'), isNull);
    });

    test('rejects invalid plugin deep links', () {
      expect(parsePluginDeepLink(''), isNull);
      expect(
        parsePluginDeepLink('kimi-code://plugins/a/\u0000b'),
        isNull,
      );
      expect(parsePluginDeepLink('http://plugins/a/b'), isNull);
      expect(parsePluginDeepLink('kimi-code://other/a/b'), isNull);
      expect(parsePluginDeepLink('kimi-code://plugins/-bad/item'), isNull);
      expect(parsePluginDeepLink('kimi-code://plugins/foo/../bar'), isNull);
      expect(parsePluginDeepLink('kimi-code://plugins/foo/./bar'), isNull);
      expect(parsePluginDeepLink('kimi-code://plugins/foo//bar'), isNull);
      expect(parsePluginDeepLink('kimi-code://plugins/foo/a%2Fb'), isNull);
      expect(parsePluginDeepLink('kimi-code://user@plugins/foo/bar'), isNull);
      expect(parsePluginDeepLink('kimi-code://plugins/${'a' * 129}/x'), isNull);
    });

    test('encodePluginItemUrl encodes segments and round-trips', () {
      final url = encodePluginItemUrl('my-plugin', 'items/a b/文件');
      expect(url, startsWith('kimi-code://plugins/my-plugin/items/a%20b/'));
      final parsed = parsePluginDeepLink(url);
      expect(parsed, isNotNull);
      expect(parsed!.pluginId, 'my-plugin');
      expect(parsed.itemId, 'items/a b/文件');

      final canary = encodePluginItemUrl('p', 'item', canary: true);
      expect(canary, 'kimi-code-canary://plugins/p/item');
    });

    test('isValidPluginDeepLinkId enforces charset and length', () {
      expect(isValidPluginDeepLinkId('plugin-1._a'), isTrue);
      expect(isValidPluginDeepLinkId(''), isFalse);
      expect(isValidPluginDeepLinkId('-bad'), isFalse);
      expect(isValidPluginDeepLinkId('bad id'), isFalse);
      expect(isValidPluginDeepLinkId('a' * 128), isTrue);
      expect(isValidPluginDeepLinkId('a' * 129), isFalse);
    });
  });

  group('quote and attachment serialization', () {
    test('serializeAttachment and parseAttachmentLinks round-trip comments',
        () {
      const attrs = AttachmentAttrs(
        attId: 'att_01',
        name: '截图.png',
        kind: AttachmentKind.image,
        comment: '请看这里',
      );
      final link = serializeAttachment(attrs);
      final match = parseAttachmentLinks(link).single;
      expect(match.attId, 'att_01');
      expect(match.name, '截图.png');
      expect(match.comment, '请看这里');
      expect(match.wireStart, 0);
      expect(match.wireEnd, link.length);
    });

    test('decodeQuoteAttrs parses text/source/comment', () {
      final encoded =
          '${encodeWireComponent('[a](kimi-code-composer://attachments/att_1)')}'
          '?source=${encodeWireComponent('src/x.md')}'
          '?comment=${encodeWireComponent('备注')}';
      final attrs = decodeQuoteAttrs(encoded);
      expect(attrs.text, '[a](kimi-code-composer://attachments/att_1)');
      expect(attrs.source, 'src/x.md');
      expect(attrs.comment, '备注');
    });

    test('quotePillLabel truncates long text and handles markdown table', () {
      expect(quotePillLabel(''), '…');
      expect(quotePillLabel('hello world'), 'hello world');
      expect(quotePillLabel('a' * 20).length, QUOTE_LABEL_MAX);
      expect(quotePillLabel('| a | b |\n| --- | --- |\n| x | y |'), 'x | y');
    });
  });
}

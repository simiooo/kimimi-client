import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/features/chat/ui/chat_link_handler.dart';
import 'package:kimi_client/features/chat/ui/chat_markdown.dart';
import 'package:kimi_client/features/preview/preview_feature.dart';
import 'package:kimi_protocol/wire.dart';
import 'package:material_ui/material_ui.dart';

Widget _pumpMarkdownShell(
  Widget child, {
  List<Override> overrides = const <Override>[],
}) {
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      theme: KimiTheme.light(),
      home: Scaffold(
        body: Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    ),
  );
}

void main() {
  group('classifyChatLink', () {
    test('文件 mention 行号与 URL 编码空格', () {
      final colon = classifyChatLink('docs/guide.md:12');
      expect(colon.kind, ChatLinkKind.file);
      expect(colon.path, 'docs/guide.md');
      expect(colon.line, 12);

      final hash = classifyChatLink('docs/guide.md#L8');
      expect(hash.kind, ChatLinkKind.file);
      expect(hash.path, 'docs/guide.md');
      expect(hash.line, 8);

      final encoded = classifyChatLink('docs/my%20guide.md#L3');
      expect(encoded.kind, ChatLinkKind.file);
      expect(encoded.path, 'docs/my guide.md');
      expect(encoded.line, 3);

      final mention = buildMentionHref(
        MentionKind.file,
        'notes/hello world.md',
      );
      final fromMention = classifyChatLink(mention);
      expect(fromMention.kind, ChatLinkKind.file);
      expect(fromMention.path, 'notes/hello world.md');
    });

    test('目录 mention（尾 /）', () {
      final href = buildMentionHref(MentionKind.folder, 'lib/features');
      final folder = classifyChatLink(href);
      expect(folder.kind, ChatLinkKind.folder);
      expect(folder.path, 'lib/features/');
      expect(classifyChatLink('src/').kind, ChatLinkKind.folder);
    });

    test('Windows、POSIX、相对路径与 file://', () {
      final win = classifyChatLink(r'C:\Users\me\project\main.dart:7');
      expect(win.kind, ChatLinkKind.file);
      expect(win.path, r'C:\Users\me\project\main.dart');
      expect(win.line, 7);

      final winSlash = classifyChatLink('C:/work/app.dart');
      expect(winSlash.kind, ChatLinkKind.file);
      expect(winSlash.path, 'C:/work/app.dart');

      final posix = classifyChatLink('/etc/hosts');
      expect(posix.kind, ChatLinkKind.file);
      expect(posix.path, '/etc/hosts');

      final api = classifyChatLink('/api/v1/preview/manifest');
      expect(api.kind, ChatLinkKind.file);
      expect(api.path, '/api/v1/preview/manifest');

      final relative = classifyChatLink('./README.md');
      expect(relative.kind, ChatLinkKind.file);
      expect(relative.path, './README.md');

      final bare = classifyChatLink('README:12');
      expect(bare.kind, ChatLinkKind.file);
      expect(bare.path, 'README');
      expect(bare.line, 12);

      final fileUri = classifyChatLink('file:///home/me/a%20b.md#L4');
      expect(fileUri.kind, ChatLinkKind.file);
      expect(fileUri.path, '/home/me/a b.md');
      expect(fileUri.line, 4);
    });

    test('外部协议与未知协议', () {
      final https = classifyChatLink('https://example.com/a?b=1#c');
      expect(https.kind, ChatLinkKind.external);
      expect(https.uri?.toString(), 'https://example.com/a?b=1#c');

      final http = classifyChatLink('http://example.com');
      expect(http.kind, ChatLinkKind.external);

      final mail = classifyChatLink('mailto:someone@example.com');
      expect(mail.kind, ChatLinkKind.external);
      expect(mail.uri?.scheme, 'mailto');

      final tel = classifyChatLink('tel:+123456');
      expect(tel.kind, ChatLinkKind.external);

      expect(
        classifyChatLink('javascript:alert(1)').kind,
        ChatLinkKind.unsupported,
      );
      expect(classifyChatLink('').kind, ChatLinkKind.unsupported);
    });

    test('锚点与 session / skill mention', () {
      expect(classifyChatLink('#section-1').kind, ChatLinkKind.anchor);
      expect(classifyChatLink('?tab=2').kind, ChatLinkKind.anchor);

      final sessionHref = buildMentionHref(MentionKind.session, 'sess-123');
      final session = classifyChatLink(sessionHref);
      expect(session.kind, ChatLinkKind.session);
      expect(session.sessionId, 'sess-123');

      final skillHref = buildMentionHref(MentionKind.skill, 'review');
      final skill = classifyChatLink(skillHref);
      expect(skill.kind, ChatLinkKind.skill);
      expect(skill.path, 'review');
    });
  });

  group('ChatMarkdown 链接点击', () {
    testWidgets('外部 https 链接交给外部启动器，不触发预览', (tester) async {
      final launched = <Uri>[];
      final previews = <PreviewTargetModel>[];
      await tester.pumpWidget(
        _pumpMarkdownShell(
          const ChatMarkdown(
            '[官网](https://example.com/a)',
            sessionId: 'sess-1',
            hostId: 'h1',
          ),
          overrides: <Override>[
            chatExternalLinkLauncherProvider.overrideWithValue((uri) async {
              launched.add(uri);
              return true;
            }),
            chatPreviewTargetOpenerProvider.overrideWithValue((
              context,
              target,
              hostId,
            ) async {
              previews.add(target);
            }),
          ],
        ),
      );
      await tester.pump();
      await tester.tapOnText(find.textRange.ofSubstring('官网'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(launched, hasLength(1));
      expect(launched.single.toString(), 'https://example.com/a');
      expect(previews, isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('内部文件链接走会话预览目标，不触发外部启动器', (tester) async {
      final launched = <Uri>[];
      final previews = <PreviewTargetModel>[];
      final openedHosts = <String>[];
      await tester.pumpWidget(
        _pumpMarkdownShell(
          const ChatMarkdown(
            '[说明](docs/guide.md#L8)',
            sessionId: 'sess-1',
            hostId: 'h1',
          ),
          overrides: <Override>[
            chatExternalLinkLauncherProvider.overrideWithValue((uri) async {
              launched.add(uri);
              return true;
            }),
            chatPreviewTargetOpenerProvider.overrideWithValue((
              context,
              target,
              hostId,
            ) async {
              previews.add(target);
              openedHosts.add(hostId);
            }),
          ],
        ),
      );
      await tester.pump();
      await tester.tapOnText(find.textRange.ofSubstring('说明'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(launched, isEmpty);
      expect(previews, hasLength(1));
      final target = previews.single;
      expect(target.kind, PreviewKind.markdown);
      expect(target.source.path, 'docs/guide.md');
      expect(target.source.sessionId, 'sess-1');
      expect(target.line, 8);
      expect(openedHosts, <String>['h1']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('无 session/workspace 时提示无法定位且不调用 opener', (tester) async {
      final previews = <PreviewTargetModel>[];
      await tester.pumpWidget(
        _pumpMarkdownShell(
          const ChatMarkdown('[说明](docs/guide.md)'),
          overrides: <Override>[
            chatExternalLinkLauncherProvider.overrideWithValue(
              (uri) async => true,
            ),
            chatPreviewTargetOpenerProvider.overrideWithValue((
              context,
              target,
              hostId,
            ) async {
              previews.add(target);
            }),
          ],
        ),
      );
      await tester.pump();
      await tester.tapOnText(find.textRange.ofSubstring('说明'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(previews, isEmpty);
      expect(find.text('暂时无法定位该文件所属的项目'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}

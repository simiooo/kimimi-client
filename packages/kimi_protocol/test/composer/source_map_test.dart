import 'package:kimi_protocol/composer.dart';
import 'package:kimi_protocol/wire.dart';
import 'package:test/test.dart';

void main() {
  const mixedWire =
      '请检查 [login.ts](src/auth/login.ts) 和 [review](kimi-code://skill/review?path=skills%2Freview) '
      '🖼️ 以及 [截图.png](kimi-code-composer://attachments/att_01) 结尾';
  const expectedDisplay = '请检查 @login.ts 和 @review 🖼️ 以及 📎截图.png 结尾';

  group('ComposerSourceMap.parse', () {
    test('produces contiguous segments covering wire and display text', () {
      final map = ComposerSourceMap.parse(mixedWire);
      expect(map.wireText, mixedWire);
      expect(map.displayText, expectedDisplay);
      expect(
        map.segments.map((s) => s.displayText).join(),
        map.displayText,
      );
      expect(
        map.segments
            .map((s) => map.wireText.substring(s.wireStart, s.wireEnd))
            .join(),
        map.wireText,
      );
      expect(map.segments.first.wireStart, 0);
      expect(map.segments.first.displayStart, 0);
      expect(map.segments.last.wireEnd, mixedWire.length);
      expect(map.segments.last.displayEnd, expectedDisplay.length);
      for (var i = 1; i < map.segments.length; i++) {
        expect(
          map.segments[i].wireStart,
          map.segments[i - 1].wireEnd,
          reason: 'wire segments contiguous at $i',
        );
        expect(
          map.segments[i].displayStart,
          map.segments[i - 1].displayEnd,
          reason: 'display segments contiguous at $i',
        );
      }
      expect(
        map.segments.map((s) => s.kind).toList(),
        <ComposerSegmentKind>[
          ComposerSegmentKind.text,
          ComposerSegmentKind.mention,
          ComposerSegmentKind.text,
          ComposerSegmentKind.mention,
          ComposerSegmentKind.text,
          ComposerSegmentKind.inlineAttachment,
          ComposerSegmentKind.text,
        ],
      );
    });

    test('populates mention and attachment metadata', () {
      final map = ComposerSourceMap.parse(mixedWire);
      final mentionFile = map.segments[1];
      expect(mentionFile.kind, ComposerSegmentKind.mention);
      expect(mentionFile.displayText, '@login.ts');
      expect(mentionFile.label, 'login.ts');
      expect(mentionFile.href, 'src/auth/login.ts');
      expect(mentionFile.mentionKind, MentionKind.file);
      expect(mentionFile.extra, <String, Object?>{'path': 'src/auth/login.ts'});

      final mentionSkill = map.segments[3];
      expect(mentionSkill.mentionKind, MentionKind.skill);
      expect(mentionSkill.label, 'review');
      expect(
          mentionSkill.href, 'kimi-code://skill/review?path=skills%2Freview');
      expect(mentionSkill.extra, <String, Object?>{'path': 'skills/review'});

      final attachment = map.segments[5];
      expect(attachment.kind, ComposerSegmentKind.inlineAttachment);
      expect(attachment.displayText, '📎截图.png');
      expect(attachment.label, '截图.png');
      expect(
        attachment.href,
        'kimi-code-composer://attachments/att_01',
      );
      expect(attachment.mentionKind, isNull);
      expect(attachment.extra, <String, Object?>{
        'attId': 'att_01',
        'kind': 'file',
      });
    });

    test('handles plain text with identity mapping', () {
      final map = ComposerSourceMap.parse('普通文本 abc 🖼️');
      expect(map.displayText, '普通文本 abc 🖼️');
      expect(map.segments, hasLength(1));
      expect(map.segments.single.kind, ComposerSegmentKind.text);
      for (var i = 0; i <= map.wireText.length; i++) {
        expect(map.displayToWire(i), i);
        expect(map.wireToDisplay(i), i);
      }
      expect(map.snapCursorToTokenBoundary(3), 3);
      final deletion = map.expandDeletionToTokens(2, 5);
      expect(deletion.wireStart, 2);
      expect(deletion.wireEnd, 5);
      expect(deletion.displayStart, 2);
      expect(deletion.displayEnd, 5);
    });

    test('handles empty wire text', () {
      final map = ComposerSourceMap.parse('');
      expect(map.displayText, '');
      expect(map.segments, isEmpty);
      expect(map.displayToWire(0), 0);
      expect(map.wireToDisplay(0), 0);
      expect(map.displayToWire(-3), 0);
      expect(map.wireToDisplay(10), 0);
      expect(map.snapCursorToTokenBoundary(0), 0);
      final deletion = map.expandDeletionToTokens(0, 0);
      expect(deletion.wireStart, 0);
      expect(deletion.wireEnd, 0);
    });

    test('handles adjacent tokens without text between them', () {
      const wire = '[a.ts](a.ts)[b.ts](b.ts)';
      final map = ComposerSourceMap.parse(wire);
      expect(map.segments, hasLength(2));
      expect(map.segments[0].kind, ComposerSegmentKind.mention);
      expect(map.segments[1].kind, ComposerSegmentKind.mention);
      expect(map.segments[0].displayEnd, map.segments[1].displayStart);
      expect(map.segments[0].wireEnd, map.segments[1].wireStart);
      expect(map.displayText, '@a.ts@b.ts');
    });

    test('decodes escaped mention labels and encoded paths', () {
      final href = buildMentionHref(MentionKind.file, 'src/a[b].ts');
      final wire = encodeMentionLink('a[b].ts', href);
      final map = ComposerSourceMap.parse(wire);
      expect(map.segments, hasLength(1));
      final segment = map.segments.single;
      expect(segment.kind, ComposerSegmentKind.mention);
      expect(segment.displayText, '@a[b].ts');
      expect(segment.label, 'a[b].ts');
      expect(segment.extra, <String, Object?>{'path': 'src/a[b].ts'});
      expect(segment.wireStart, 0);
      expect(segment.wireEnd, wire.length);
    });
  });

  group('ComposerSourceMap mapping', () {
    test('displayToWire is strictly monotonic and boundary aligned', () {
      final map = ComposerSourceMap.parse(mixedWire);
      var previous = -1;
      for (var d = 0; d <= map.displayText.length; d++) {
        final wire = map.displayToWire(d);
        expect(wire, greaterThan(previous), reason: 'strict at d=$d');
        previous = wire;
        expect(wire, inInclusiveRange(0, map.wireText.length));
      }
      expect(map.displayToWire(map.displayText.length), map.wireText.length);

      for (final segment in map.segments) {
        expect(
          map.displayToWire(segment.displayStart),
          segment.wireStart,
          reason: 'displayStart->wireStart for $segment',
        );
        expect(
          map.displayToWire(segment.displayEnd),
          segment.wireEnd,
          reason: 'displayEnd->wireEnd for $segment',
        );
      }
    });

    test('wireToDisplay is monotonic and boundary aligned', () {
      final map = ComposerSourceMap.parse(mixedWire);
      var previous = -1;
      for (var w = 0; w <= map.wireText.length; w++) {
        final display = map.wireToDisplay(w);
        expect(display, greaterThanOrEqualTo(previous));
        previous = display;
        expect(display, inInclusiveRange(0, map.displayText.length));
      }
      expect(map.wireToDisplay(map.wireText.length), map.displayText.length);

      for (final segment in map.segments) {
        expect(
          map.wireToDisplay(segment.wireStart),
          segment.displayStart,
          reason: 'wireStart->displayStart for $segment',
        );
        expect(
          map.wireToDisplay(segment.wireEnd),
          segment.displayEnd,
          reason: 'wireEnd->displayEnd for $segment',
        );
      }
    });

    test('display offset round-trips through displayToWire/wireToDisplay', () {
      final map = ComposerSourceMap.parse(mixedWire);
      for (var d = 0; d <= map.displayText.length; d++) {
        final w = map.displayToWire(d);
        expect(
          map.wireToDisplay(w),
          d,
          reason: 'roundtrip at display offset $d (wire $w)',
        );
      }
    });

    test('token interior offsets map inside token wire range', () {
      final map = ComposerSourceMap.parse(mixedWire);
      final mention = map.segments[1];
      for (var d = mention.displayStart + 1; d < mention.displayEnd; d++) {
        final w = map.displayToWire(d);
        expect(w, greaterThan(mention.wireStart));
        expect(w, lessThan(mention.wireEnd));
        expect(map.wireToDisplay(w), d);
      }
      final attachment = map.segments[5];
      for (var d = attachment.displayStart + 1;
          d < attachment.displayEnd;
          d++) {
        final w = map.displayToWire(d);
        expect(w, greaterThan(attachment.wireStart));
        expect(w, lessThan(attachment.wireEnd));
      }
    });

    test('clamps out-of-range offsets', () {
      final map = ComposerSourceMap.parse(mixedWire);
      expect(map.displayToWire(-10), 0);
      expect(map.displayToWire(9999), map.wireText.length);
      expect(map.wireToDisplay(-10), 0);
      expect(map.wireToDisplay(9999), map.displayText.length);
    });
  });

  group('expandDeletionToTokens', () {
    test('expands partial mention deletion to full token and full wire link',
        () {
      final map = ComposerSourceMap.parse(mixedWire);
      final mention = map.segments[1];
      final rawLink = mixedWire.substring(mention.wireStart, mention.wireEnd);
      expect(rawLink, '[login.ts](src/auth/login.ts)');

      final result = map.expandDeletionToTokens(
        mention.displayStart + 1,
        mention.displayStart + 3,
      );
      expect(result.displayStart, mention.displayStart);
      expect(result.displayEnd, mention.displayEnd);
      expect(result.wireStart, mention.wireStart);
      expect(result.wireEnd, mention.wireEnd);
      expect(result.wireEnd - result.wireStart, rawLink.length);
    });

    test('expands partial attachment deletion and keeps contiguous text start',
        () {
      final map = ComposerSourceMap.parse(mixedWire);
      final attachment = map.segments[5];
      final start = attachment.displayStart - 2;
      final result =
          map.expandDeletionToTokens(start, attachment.displayStart + 1);
      expect(result.displayStart, start);
      expect(result.displayEnd, attachment.displayEnd);
      expect(result.wireEnd, attachment.wireEnd);
      expect(
        result.wireEnd - result.wireStart,
        mixedWire
            .substring(attachment.wireStart - 2, attachment.wireEnd)
            .length,
      );
    });

    test('keeps fully covered token range unchanged', () {
      final map = ComposerSourceMap.parse(mixedWire);
      final mention = map.segments[1];
      final result = map.expandDeletionToTokens(
        mention.displayStart,
        mention.displayEnd,
      );
      expect(result.displayStart, mention.displayStart);
      expect(result.displayEnd, mention.displayEnd);
      expect(result.wireStart, mention.wireStart);
      expect(result.wireEnd, mention.wireEnd);
    });

    test('expands across adjacent tokens when deletion touches both', () {
      final map = ComposerSourceMap.parse('[a.ts](a.ts)[b.ts](b.ts)');
      final first = map.segments[0];
      final second = map.segments[1];
      final result = map.expandDeletionToTokens(
        first.displayEnd - 1,
        first.displayEnd + 1,
      );
      expect(result.displayStart, first.displayStart);
      expect(result.displayEnd, second.displayEnd);
      expect(result.wireStart, first.wireStart);
      expect(result.wireEnd, second.wireEnd);
    });

    test('handles reversed input range and clamps out-of-range', () {
      final map = ComposerSourceMap.parse(mixedWire);
      final mention = map.segments[1];
      final result = map.expandDeletionToTokens(
        mention.displayStart + 3,
        mention.displayStart + 1,
      );
      expect(result.displayStart, mention.displayStart);
      expect(result.displayEnd, mention.displayEnd);
      final clamped = map.expandDeletionToTokens(-10, 9999);
      expect(clamped.displayStart, 0);
      expect(clamped.displayEnd, map.displayText.length);
      expect(clamped.wireStart, 0);
      expect(clamped.wireEnd, map.wireText.length);
    });
  });

  group('snapCursorToTokenBoundary', () {
    test('snaps interior offsets to nearest token boundary (tie goes left)',
        () {
      final map = ComposerSourceMap.parse(mixedWire);
      final mention = map.segments[1];
      // 左半吸附左边界
      expect(
        map.snapCursorToTokenBoundary(mention.displayStart + 1),
        mention.displayStart,
      );
      // 右半吸附右边界
      expect(
        map.snapCursorToTokenBoundary(mention.displayEnd - 1),
        mention.displayEnd,
      );
      // 等距取左边界
      final displayLength = mention.displayLength;
      expect(displayLength, 9); // '@login.ts'
      expect(
        map.snapCursorToTokenBoundary(mention.displayStart + 4),
        mention.displayStart,
      );
      expect(
        map.snapCursorToTokenBoundary(mention.displayStart + 5),
        mention.displayEnd,
      );
    });

    test('leaves boundaries and plain text positions unchanged', () {
      final map = ComposerSourceMap.parse(mixedWire);
      final mention = map.segments[1];
      expect(
        map.snapCursorToTokenBoundary(mention.displayStart),
        mention.displayStart,
      );
      expect(
        map.snapCursorToTokenBoundary(mention.displayEnd),
        mention.displayEnd,
      );
      expect(map.snapCursorToTokenBoundary(0), 0);
      expect(map.snapCursorToTokenBoundary(2), 2);
      expect(
        map.snapCursorToTokenBoundary(map.displayText.length),
        map.displayText.length,
      );
      expect(map.snapCursorToTokenBoundary(-1), 0);
      expect(map.snapCursorToTokenBoundary(9999), map.displayText.length);
    });

    test('snaps offsets inside multipart emoji attachment pill', () {
      final map = ComposerSourceMap.parse(
        '[图](kimi-code-composer://attachments/att_01)',
      );
      final segment = map.segments.single;
      expect(segment.displayText, '📎图');
      expect(segment.displayLength, 3);
      // 落在 📎 代理对中间也吸附到边界
      expect(map.snapCursorToTokenBoundary(1), segment.displayStart);
      expect(map.snapCursorToTokenBoundary(2), segment.displayEnd);
      expect(map.snapCursorToTokenBoundary(1), 0);
    });
  });

  group('ComposerSegment value semantics', () {
    test('implements equality, hashCode and copyWith', () {
      const segment = ComposerSegment(
        kind: ComposerSegmentKind.mention,
        displayText: '@a.ts',
        wireStart: 0,
        wireEnd: 12,
        displayStart: 0,
        displayEnd: 5,
        href: 'a.ts',
        label: 'a.ts',
        extra: <String, Object?>{'path': 'a.ts'},
        mentionKind: MentionKind.file,
      );
      final copied = segment.copyWith(wireEnd: 13);
      expect(copied.wireEnd, 13);
      expect(segment.wireEnd, 12);
      expect(
        segment,
        const ComposerSegment(
          kind: ComposerSegmentKind.mention,
          displayText: '@a.ts',
          wireStart: 0,
          wireEnd: 12,
          displayStart: 0,
          displayEnd: 5,
          href: 'a.ts',
          label: 'a.ts',
          extra: <String, Object?>{'path': 'a.ts'},
          mentionKind: MentionKind.file,
        ),
      );
      expect(segment.hashCode, isA<int>());
      expect(segment.toString(), contains('ComposerSegment'));
    });
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/auth/domain/invite_link.dart';

void main() {
  group('parseInviteLink', () {
    test('parses kimiapp://invite with encoded url and code', () {
      final parsed = parseInviteLink(
        'kimiapp://invite?url=http%3A%2F%2F192.168.31.47%3A18800%2F&code=INV-ABC',
      );
      expect(parsed.baseUrl, 'http://192.168.31.47:18800');
      expect(parsed.code, 'INV-ABC');
      expect(parsed.hasBaseUrl, isTrue);
    });

    test('accepts kimi-gateway scheme alias', () {
      final parsed = parseInviteLink(
        'kimi-gateway://invite?url=https%3A%2F%2Fgw.example.com&code=CODE9',
      );
      expect(parsed.baseUrl, 'https://gw.example.com');
      expect(parsed.code, 'CODE9');
    });

    test('invite link without url yields null baseUrl', () {
      final parsed = parseInviteLink('kimiapp://invite?code=ONLYCODE');
      expect(parsed.baseUrl, isNull);
      expect(parsed.code, 'ONLYCODE');
    });

    test('pure invite code returns code with null baseUrl', () {
      final parsed = parseInviteLink('  INV-123  ');
      expect(parsed.baseUrl, isNull);
      expect(parsed.code, 'INV-123');
    });

    test('invite link missing code throws FormatException', () {
      expect(
        () => parseInviteLink('kimiapp://invite?url=http%3A%2F%2Fh%3A18800'),
        throwsFormatException,
      );
      expect(
        () => parseInviteLink('kimiapp://other?code=ABC'),
        throwsFormatException,
      );
    });

    test('https URL is rejected with friendly message', () {
      expect(
        () => parseInviteLink('https://example.com/invite?code=ABC'),
        throwsFormatException,
      );
    });

    test('empty input throws FormatException', () {
      expect(() => parseInviteLink(''), throwsFormatException);
      expect(() => parseInviteLink('   '), throwsFormatException);
    });

    test('JSON QR invite content is parsed', () {
      final parsed = parseInviteLink(
        '{"url":"http://h:18800","code":"JSON-CODE","name":"网关"}',
      );
      expect(parsed.baseUrl, 'http://h:18800');
      expect(parsed.code, 'JSON-CODE');
      expect(parsed.name, '网关');
    });
  });

  group('extractInviteCode', () {
    test('decodes URL encoded code', () {
      expect(extractInviteCode('ABC%2D123'), 'ABC-123');
      expect(extractInviteCode('ABC+123'), 'ABC 123');
    });

    test('extracts code from query string', () {
      expect(extractInviteCode('https://gw/invite?code=Q-777&x=1'), 'Q-777');
    });

    test('rejects empty or malformed values', () {
      expect(() => extractInviteCode('   '), throwsFormatException);
      expect(
        () => extractInviteCode('http://bad.example'),
        throwsFormatException,
      );
    });
  });
}

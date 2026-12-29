import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/hosts/domain/host_import_parser.dart';

void main() {
  group('normalizeBaseUrl', () {
    test('strips trailing slash', () {
      expect(normalizeBaseUrl('http://h:18800/'), 'http://h:18800');
      expect(normalizeBaseUrl('https://example.com///'), 'https://example.com');
    });

    test('strips single and duplicate /api/v1 suffix', () {
      expect(normalizeBaseUrl('http://h:18800/api/v1'), 'http://h:18800');
      expect(normalizeBaseUrl('http://h:18800/api/v1/'), 'http://h:18800');
      expect(
        normalizeBaseUrl('http://h:18800/api/v1/api/v1/'),
        'http://h:18800',
      );
    });

    test('preserves proxy path prefix while normalizing case', () {
      expect(
        normalizeBaseUrl('HTTPS://Example.COM/gw/api/v1/'),
        'https://example.com/gw',
      );
    });

    test('drops query and fragment', () {
      expect(
        normalizeBaseUrl('http://h:58627/?token=abc#token=def'),
        'http://h:58627',
      );
    });

    test('rejects empty, missing scheme, missing host and unsafe schemes', () {
      expect(() => normalizeBaseUrl(''), throwsFormatException);
      expect(() => normalizeBaseUrl('   '), throwsFormatException);
      expect(
        () => normalizeBaseUrl('192.168.1.2:18800'),
        throwsFormatException,
      );
      expect(() => normalizeBaseUrl('http://'), throwsFormatException);
      expect(
        () => normalizeBaseUrl('javascript:alert(1)'),
        throwsFormatException,
      );
      expect(
        () => normalizeBaseUrl('file:///etc/passwd'),
        throwsFormatException,
      );
      expect(() => normalizeBaseUrl('ftp://h/'), throwsFormatException);
    });
  });

  group('parseHostImportText', () {
    test('parses plain http/https url', () {
      final result = parseHostImportText('http://192.168.31.47:18800/');
      expect(result.kind, HostImportKind.url);
      expect(result.baseUrl, 'http://192.168.31.47:18800');
      expect(result.token, isNull);
      expect(result.displayText, 'http://192.168.31.47:18800');
    });

    test('extracts #token= fragment and strips sensitive fragment', () {
      final result = parseHostImportText(
        'http://192.168.1.20:58627/#token=s3cr3t-token-value',
      );
      expect(result.kind, HostImportKind.linkWithToken);
      expect(result.baseUrl, 'http://192.168.1.20:58627');
      expect(result.token, 's3cr3t-token-value');
      expect(result.displayText, 'http://192.168.1.20:58627');
      expect(result.displayText.contains('s3cr3t'), isFalse);
      expect(result.toString().contains('s3cr3t'), isFalse);
    });

    test('extracts ?token= query parameter', () {
      final result = parseHostImportText('http://host/?token=abcd');
      expect(result.kind, HostImportKind.linkWithToken);
      expect(result.baseUrl, 'http://host');
      expect(result.token, 'abcd');
      expect(result.displayText.contains('abcd'), isFalse);
    });

    test('handles fragment with extra params and encoded token', () {
      final result = parseHostImportText(
        'https://gw.example.com/api/v1/#foo=1&token=abc%2D123&bar=2',
      );
      expect(result.baseUrl, 'https://gw.example.com');
      expect(result.token, 'abc-123');
      expect(result.displayText, 'https://gw.example.com');
    });

    test('parses kimiapp://invite link returning url and code', () {
      final result = parseHostImportText(
        'kimiapp://invite?url=http%3A%2F%2F192.168.31.47%3A18800&code=INVITE-42',
      );
      expect(result.kind, HostImportKind.invite);
      expect(result.isInvite, isTrue);
      expect(result.inviteUrl, 'http://192.168.31.47:18800');
      expect(result.inviteCode, 'INVITE-42');
      expect(result.displayText, 'http://192.168.31.47:18800');
    });

    test('invite link without code throws FormatException', () {
      expect(
        () =>
            parseHostImportText('kimiapp://invite?url=http%3A%2F%2Fh%3A18800'),
        throwsFormatException,
      );
      expect(
        () => parseHostImportText('kimiapp://other?code=abc'),
        throwsFormatException,
      );
    });

    test('parses JSON with url, token and name tolerating unknown fields', () {
      final result = parseHostImportText(
        '{"url":"http://h:58627/","token":"tok-9","name":"家里电脑","v":1,"extra":true}',
      );
      expect(result.kind, HostImportKind.json);
      expect(result.baseUrl, 'http://h:58627');
      expect(result.token, 'tok-9');
      expect(result.name, '家里电脑');
      expect(result.displayText, 'http://h:58627');
      expect(result.toString().contains('tok-9'), isFalse);
    });

    test('JSON with code and no token is treated as invite', () {
      final result = parseHostImportText(
        '{"url":"http://h:18800","code":"CODE-1","name":"网关"}',
      );
      expect(result.kind, HostImportKind.invite);
      expect(result.inviteCode, 'CODE-1');
      expect(result.inviteUrl, 'http://h:18800');
    });

    test('invalid JSON or JSON without url throws FormatException', () {
      expect(() => parseHostImportText('{bad json'), throwsFormatException);
      expect(() => parseHostImportText('{"token":"x"}'), throwsFormatException);
    });

    test('rejects empty input and unsafe schemes', () {
      expect(() => parseHostImportText(''), throwsFormatException);
      expect(() => parseHostImportText('   '), throwsFormatException);
      expect(
        () => parseHostImportText('javascript:alert(1)'),
        throwsFormatException,
      );
      expect(
        () => parseHostImportText('file:///etc/passwd'),
        throwsFormatException,
      );
      expect(
        () => parseHostImportText('192.168.1.2:18800'),
        throwsFormatException,
      );
    });
  });
}

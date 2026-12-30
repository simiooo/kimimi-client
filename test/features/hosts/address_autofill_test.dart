import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/hosts/domain/address_autofill.dart';

void main() {
  mainPartialIpTests();
  group('normalizeGatewayAddressInput', () {
    test('补全裸 IP 的协议与默认端口', () {
      expect(
        normalizeGatewayAddressInput('192.168.31.47'),
        'http://192.168.31.47:18800',
      );
      expect(
        normalizeGatewayAddressInput('localhost'),
        'http://localhost:18800',
      );
    });

    test('保留用户显式端口', () {
      expect(
        normalizeGatewayAddressInput('192.168.31.47:9000'),
        'http://192.168.31.47:9000',
      );
      expect(
        normalizeGatewayAddressInput('192.168.31.47:18800'),
        'http://192.168.31.47:18800',
      );
    });

    test('http 无端口补 18800 并清洗尾部斜杠与 /api/v1', () {
      expect(
        normalizeGatewayAddressInput('http://192.168.31.47/'),
        'http://192.168.31.47:18800',
      );
      expect(
        normalizeGatewayAddressInput('192.168.31.47:18800/api/v1/'),
        'http://192.168.31.47:18800',
      );
    });

    test('https 未写端口保持默认 443，不强行补 18800', () {
      expect(
        normalizeGatewayAddressInput('https://gw.example.com'),
        'https://gw.example.com',
      );
      expect(
        normalizeGatewayAddressInput('https://gw.example.com:8443'),
        'https://gw.example.com:8443',
      );
    });

    test('IPv6 裸地址与方括号地址正确包方括号并补端口', () {
      expect(
        normalizeGatewayAddressInput('[fd00::1234]'),
        'http://[fd00::1234]:18800',
      );
      expect(
        normalizeGatewayAddressInput('[fd00::1234]:9000'),
        'http://[fd00::1234]:9000',
      );
      expect(
        normalizeGatewayAddressInput('fd00::1234'),
        'http://[fd00::1234]:18800',
      );
    });

    test('空白输入返回空串', () {
      expect(normalizeGatewayAddressInput(''), '');
      expect(normalizeGatewayAddressInput('   '), '');
    });

    test('非法 scheme、自定义深链与内部空白抛 FormatException', () {
      expect(
        () => normalizeGatewayAddressInput('ftp://bad'),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            '仅支持 http:// 或 https:// 地址',
          ),
        ),
      );
      expect(
        () => normalizeGatewayAddressInput(
          'kimiapp://bootstrap?url=http%3A%2F%2Fh%3A18800&token=AB12CD34',
        ),
        throwsFormatException,
      );
      expect(
        () => normalizeGatewayAddressInput('192.168.1.8 18800'),
        throwsFormatException,
      );
      expect(
        () => normalizeGatewayAddressInput('http://'),
        throwsFormatException,
      );
    });

    test('tryNormalizeGatewayAddressInput 对非法输入返回 null', () {
      expect(tryNormalizeGatewayAddressInput('ftp://bad'), isNull);
      expect(tryNormalizeGatewayAddressInput('   '), isNull);
      expect(
        tryNormalizeGatewayAddressInput('192.168.31.47'),
        'http://192.168.31.47:18800',
      );
    });
  });
}

void mainPartialIpTests() {
  test(
    'partial or out-of-range IPv4 octets are rejected instead of fake host',
    () {
      expect(tryNormalizeGatewayAddressInput('192.168'), isNull);
      expect(tryNormalizeGatewayAddressInput('192.168.1'), isNull);
      expect(tryNormalizeGatewayAddressInput('999.1.1.1'), isNull);
      expect(tryNormalizeGatewayAddressInput('http://192.168'), isNull);
      expect(
        tryNormalizeGatewayAddressInput('192.168.1.20'),
        'http://192.168.1.20:18800',
      );
      expect(
        tryNormalizeGatewayAddressInput('10.0.0.254'),
        'http://10.0.0.254:18800',
      );
    },
  );
}

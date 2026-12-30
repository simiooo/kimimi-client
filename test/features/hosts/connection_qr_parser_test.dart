import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/hosts/hosts_feature.dart';

void main() {
  group('parseConnectionQrPayload', () {
    test('解析 HTTP /connect#b= 初始化二维码', () {
      final payload = parseConnectionQrPayload(
        'http://192.168.31.47:18800/connect#b=K7M9-2Q4X',
      );
      expect(payload, isNotNull);
      expect(payload!.kind, ConnectionQrKind.bootstrap);
      expect(payload.kind.value, 'bootstrap');
      expect(payload.baseUrl, 'http://192.168.31.47:18800');
      expect(payload.token, 'K7M9-2Q4X');
      expect(payload.inviteCode, isNull);
    });

    test('解析 HTTP /connect#i= 邀请二维码', () {
      final payload = parseConnectionQrPayload(
        'http://192.168.31.47:18800/connect#i=ABCD1234efgh',
      );
      expect(payload, isNotNull);
      expect(payload!.kind, ConnectionQrKind.invite);
      expect(payload.baseUrl, 'http://192.168.31.47:18800');
      expect(payload.inviteCode, 'ABCD1234efgh');
      expect(payload.token, isNull);
    });

    test('兼容 bootstrap/invite/token/code 别名与尾部斜杠', () {
      final bootstrap = parseConnectionQrPayload(
        'https://kimi.example.com/connect/#bootstrap=K7M9-2Q4X',
      );
      expect(bootstrap?.kind, ConnectionQrKind.bootstrap);
      expect(bootstrap?.baseUrl, 'https://kimi.example.com');
      expect(bootstrap?.token, 'K7M9-2Q4X');

      final invite = parseConnectionQrPayload(
        'http://192.168.31.47:18800/connect#invite=INV-9',
      );
      expect(invite?.kind, ConnectionQrKind.invite);
      expect(invite?.inviteCode, 'INV-9');
    });

    test('URL 编码 fragment 值正确解码（%2B / %3D）', () {
      final invite = parseConnectionQrPayload(
        'http://192.168.31.47:18800/connect#i=AB%2BCD%3D%3D',
      );
      expect(invite?.kind, ConnectionQrKind.invite);
      expect(invite?.inviteCode, 'AB+CD==');

      final bootstrap = parseConnectionQrPayload(
        'http://192.168.31.47:18800/connect#b=K7M9%2D2Q4X',
      );
      expect(bootstrap?.kind, ConnectionQrKind.bootstrap);
      expect(bootstrap?.token, 'K7M9-2Q4X');
    });

    test('解析 kimiapp:// 与 kimi-gateway:// 初始化链接', () {
      final kimiapp = parseConnectionQrPayload(
        'kimiapp://bootstrap?url=http%3A%2F%2F192.168.31.47%3A18800&token=K7M9-2Q4X',
      );
      expect(kimiapp?.kind, ConnectionQrKind.bootstrap);
      expect(kimiapp?.baseUrl, 'http://192.168.31.47:18800');
      expect(kimiapp?.token, 'K7M9-2Q4X');

      final gateway = parseConnectionQrPayload(
        'kimi-gateway://bootstrap?baseUrl=http%3A%2F%2F192.168.31.47%3A18800&code=ABCD-EFGH',
      );
      expect(gateway?.kind, ConnectionQrKind.bootstrap);
      expect(gateway?.baseUrl, 'http://192.168.31.47:18800');
      expect(gateway?.token, 'ABCD-EFGH');
    });

    test('解析 kimiapp:// 与 kimi-gateway:// 邀请链接', () {
      final kimiapp = parseConnectionQrPayload(
        'kimiapp://invite?url=http%3A%2F%2F192.168.31.47%3A18800&code=INV-001',
      );
      expect(kimiapp?.kind, ConnectionQrKind.invite);
      expect(kimiapp?.baseUrl, 'http://192.168.31.47:18800');
      expect(kimiapp?.inviteCode, 'INV-001');

      final gateway = parseConnectionQrPayload(
        'kimi-gateway://invite?url=http%3A%2F%2F192.168.31.47%3A18800&code=INV-002',
      );
      expect(gateway?.kind, ConnectionQrKind.invite);
      expect(gateway?.inviteCode, 'INV-002');
    });

    test('裸 /connect 页面地址取 origin，不残留 /connect 后缀', () {
      final payload = parseConnectionQrPayload(
        'http://192.168.31.47:18800/connect',
      );
      expect(payload, isNotNull);
      expect(payload!.kind, ConnectionQrKind.address);
      expect(payload.baseUrl, 'http://192.168.31.47:18800');

      final withSlash = parseConnectionQrPayload(
        'http://192.168.31.47:18800/connect/',
      );
      expect(withSlash?.kind, ConnectionQrKind.address);
      expect(withSlash?.baseUrl, 'http://192.168.31.47:18800');
    });

    test('普通地址与裸 IP 补全默认端口', () {
      final bare = parseConnectionQrPayload('192.168.31.47');
      expect(bare?.kind, ConnectionQrKind.address);
      expect(bare?.baseUrl, 'http://192.168.31.47:18800');

      final url = parseConnectionQrPayload('http://192.168.31.47:18800');
      expect(url?.kind, ConnectionQrKind.address);
      expect(url?.baseUrl, 'http://192.168.31.47:18800');

      final https = parseConnectionQrPayload('https://kimi.example.com');
      expect(https?.kind, ConnectionQrKind.address);
      expect(https?.baseUrl, 'https://kimi.example.com');
    });

    test('垃圾字符串 / 空串 / 短码返回 null', () {
      expect(parseConnectionQrPayload(''), isNull);
      expect(parseConnectionQrPayload('   '), isNull);
      expect(parseConnectionQrPayload('!!!'), isNull);
      expect(parseConnectionQrPayload('ABCD1234efgh'), isNull);
      expect(
        parseConnectionQrPayload('kimiapp://session/s1?host_id=h1'),
        isNull,
      );
      expect(parseConnectionQrPayload('ftp://192.168.31.47'), isNull);
    });
  });
}

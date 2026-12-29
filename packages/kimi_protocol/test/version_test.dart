import 'package:kimi_protocol/kimi_protocol.dart';
import 'package:test/test.dart';

void main() {
  test('protocol version is 1', () {
    expect(kSyncProtocolVersion, 1);
  });
}

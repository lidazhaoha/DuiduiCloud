import 'package:flutter_test/flutter_test.dart';
import 'package:proxy/proxy.dart';

void main() {
  group('macOS system proxy service filtering', () {
    test('keeps active hardware services and skips Surge/VPN/disabled', () {
      const sampleOrder = '''
An asterisk (*) denotes that a network service is disabled.
(1) Ethernet
(Hardware Port: Ethernet, Device: en0)

(2) F50
(Hardware Port: F50, Device: en16)

(3) USB 10/100/1000 LAN
(Hardware Port: USB 10/100/1000 LAN, Device: en17)

(4) Wi-Fi
(Hardware Port: Wi-Fi, Device: en1)

(5) iPhone USB
(Hardware Port: iPhone USB, Device: en10)

(6) Shadowrocket
(Hardware Port: com.liguangming.Shadowrocket, Device: )

(7) Surge
(Hardware Port: com.nssurge.surge-mac, Device: )

(*) Disabled LAN
(Hardware Port: Ethernet, Device: en9)

(8) WireGuard Tunnel
(Hardware Port: WireGuard, Device: utun7)
''';

      final services = Proxy.parseMacosHardwareServices(sampleOrder);
      expect(services, [
        'Ethernet',
        'F50',
        'USB 10/100/1000 LAN',
        'Wi-Fi',
        'iPhone USB',
      ]);
    });

    test('parses networksetup proxy endpoint output and matches ownership', () {
      const surgeOutput = '''
Enabled: Yes
Server: 127.0.0.1
Port: 6152
Authenticated Proxy Enabled: 0
''';
      const duiduiOutput = '''
Enabled: Yes
Server: 127.0.0.1
Port: 7890
Authenticated Proxy Enabled: 0
''';
      const disabledOutput = '''
Enabled: No
Server:
Port: 0
Authenticated Proxy Enabled: 0
''';

      final surge = Proxy.parseMacosProxyEndpoint(surgeOutput);
      expect(surge, isNotNull);
      expect(surge!.matches('127.0.0.1', 7890), isFalse);
      expect(surge.matches('127.0.0.1', 6152), isTrue);

      final duidui = Proxy.parseMacosProxyEndpoint(duiduiOutput);
      expect(duidui, isNotNull);
      expect(duidui!.matches('127.0.0.1', 7890), isTrue);

      final disabled = Proxy.parseMacosProxyEndpoint(disabledOutput);
      expect(disabled, isNotNull);
      expect(disabled!.enabled, isFalse);
      expect(disabled.matches('127.0.0.1', 7890), isFalse);
    });
  });
}

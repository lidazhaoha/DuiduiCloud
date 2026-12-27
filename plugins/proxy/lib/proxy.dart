import 'dart:async';
import 'dart:convert';
import 'dart:io';

import "package:path/path.dart";

import 'proxy_platform_interface.dart';

enum ProxyTypes { http, https, socks }

class MacosProxyEndpoint {
  final bool enabled;
  final String server;
  final int port;

  const MacosProxyEndpoint({
    required this.enabled,
    required this.server,
    required this.port,
  });

  bool matches(String host, int targetPort) =>
      enabled && server == host && port == targetPort;
}

class _MacosManagedProxyState {
  final int port;
  final List<String> services;

  const _MacosManagedProxyState({
    required this.port,
    required this.services,
  });
}

class Proxy extends ProxyPlatform {
  static String url = "127.0.0.1";

  static const _macosNetworksetupPath = "/usr/sbin/networksetup";
  static const _macosLocaleEnv = <String, String>{
    "LANG": "C",
    "LC_ALL": "C",
  };
  static const _macosStateFileName = "duiduicloud_macos_proxy_state.json";
  static const _macosVirtualDevicePrefixes = <String>[
    "utun",
    "ppp",
    "ipsec",
    "tun",
    "tap",
    "wg",
    "tailscale",
    "feth",
  ];
  static const _macosExcludedServiceKeywords = <String>[
    "surge",
    "shadowrocket",
    "clash",
    "mihomo",
    "sing-box",
    "tailscale",
    "wireguard",
    "vpn",
    "loon",
    "stash",
    "quantumult",
    "v2ray",
  ];
  static final _bundleIdRegex = RegExp(
    r'^[a-zA-Z0-9_-]+(\.[a-zA-Z0-9_-]+){2,}$',
  );
  static final _serviceHeaderRegex = RegExp(r'^\((\d+|\*)\)\s+(.+)$');
  static final _hardwarePortRegex = RegExp(
    r'^\(Hardware Port:\s*(.+?),\s*Device:\s*(.*?)\)$',
  );

  int? _managedMacosPort;
  final Set<String> _managedMacosServices = <String>{};
  Future<void> _macosOpQueue = Future<void>.value();

  Future<T> _enqueueMacosOp<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _macosOpQueue = _macosOpQueue.catchError((Object _) {}).then((_) async {
      try {
        completer.complete(await action());
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  @override
  Future<bool?> startProxy(
    int port, [
    List<String> bypassDomain = const [],
  ]) async {
    return switch (Platform.operatingSystem) {
      "macos" => await _enqueueMacosOp(
          () => _startProxyWithMacos(port, bypassDomain),
        ),
      "linux" => await _startProxyWithLinux(port, bypassDomain),
      "windows" => await ProxyPlatform.instance.startProxy(port, bypassDomain),
      String() => false,
    };
  }

  @override
  Future<bool?> stopProxy() async {
    return switch (Platform.operatingSystem) {
      "macos" => await _enqueueMacosOp(_stopProxyWithMacos),
      "linux" => await _stopProxyWithLinux(),
      "windows" => await ProxyPlatform.instance.stopProxy(),
      String() => false,
    };
  }

  Future<String> _getKWriteConfigCmd() async {
    try {
      final res =
          await Process.run('which', ['kwriteconfig6'], runInShell: true);
      if (res.exitCode == 0) return 'kwriteconfig6';
    } catch (_) {}
    return 'kwriteconfig5';
  }

  Future<bool> _startProxyWithLinux(int port, List<String> bypassDomain) async {
    try {
      final homeDir = Platform.environment['HOME']!;
      final configDir = join(homeDir, ".config");
      final cmdList = List<List<String>>.empty(growable: true);
      final desktop = Platform.environment['XDG_CURRENT_DESKTOP'] ?? "";
      final isKDE = desktop.toUpperCase().contains("KDE");

      if (isKDE) {
        final kwriteconfig = await _getKWriteConfigCmd();
        cmdList.add(
          [
            kwriteconfig,
            "--file",
            "$configDir/kioslaverc",
            "--group",
            "Proxy Settings",
            "--key",
            "ProxyType",
            "1"
          ],
        );
        cmdList.add(
          [
            kwriteconfig,
            "--file",
            "$configDir/kioslaverc",
            "--group",
            "Proxy Settings",
            "--key",
            "NoProxyFor",
            bypassDomain.join(",")
          ],
        );
      } else {
        cmdList.add(
          ["gsettings", "set", "org.gnome.system.proxy", "mode", "manual"],
        );
        final ignoreHosts = _gnomeIgnoreHosts(bypassDomain);
        cmdList.add(
          [
            "gsettings",
            "set",
            "org.gnome.system.proxy",
            "ignore-hosts",
            ignoreHosts
          ],
        );
      }
      for (final type in ProxyTypes.values) {
        if (!isKDE) {
          cmdList.add(
            [
              "gsettings",
              "set",
              "org.gnome.system.proxy.${type.name}",
              "host",
              url
            ],
          );
          cmdList.add(
            [
              "gsettings",
              "set",
              "org.gnome.system.proxy.${type.name}",
              "port",
              "$port"
            ],
          );
        }
        if (isKDE) {
          final kwriteconfig = await _getKWriteConfigCmd();
          final protocol = type == ProxyTypes.socks ? 'socks' : 'http';
          cmdList.add(
            [
              kwriteconfig,
              "--file",
              "$configDir/kioslaverc",
              "--group",
              "Proxy Settings",
              "--key",
              "${type.name}Proxy",
              "$protocol://$url:$port"
            ],
          );
        }
      }
      if (isKDE) {
        cmdList.add([
          "dbus-send",
          "--type=method_call",
          "--dest=org.kde.KIO",
          "/KIO/kioslave",
          "org.kde.KIO.kioslave.reparseConfiguration"
        ]);
      }
      for (final cmd in cmdList) {
        await Process.run(cmd[0], cmd.sublist(1), runInShell: true);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  String _gnomeIgnoreHosts(List<String> bypassDomain) {
    final hosts = bypassDomain.map((host) {
      final prefix = RegExp(r'^(\d{1,3}(?:\.\d{1,3}){0,2})\.\*$')
          .firstMatch(host)
          ?.group(1);
      if (prefix != null) {
        final octets = prefix.split(".");
        final address = [...octets, ...List.filled(4 - octets.length, "0")];
        return "${address.join(".")}/${octets.length * 8}";
      }
      if (host.startsWith("[") && host.endsWith("]")) {
        return host.substring(1, host.length - 1);
      }
      return host;
    }).map(
        (host) => "'${host.replaceAll(r"\", r"\\").replaceAll("'", r"\'")}'");
    return "[${hosts.join(", ")}]";
  }

  Future<bool> _stopProxyWithLinux() async {
    try {
      final homeDir = Platform.environment['HOME']!;
      final configDir = join(homeDir, ".config/");
      final cmdList = List<List<String>>.empty(growable: true);
      final desktop = Platform.environment['XDG_CURRENT_DESKTOP'] ?? "";
      final isKDE = desktop.toUpperCase().contains("KDE");
      if (isKDE) {
        final kwriteconfig = await _getKWriteConfigCmd();
        cmdList.add(
          [
            kwriteconfig,
            "--file",
            "$configDir/kioslaverc",
            "--group",
            "Proxy Settings",
            "--key",
            "ProxyType",
            "0"
          ],
        );
        cmdList.add([
          "dbus-send",
          "--type=method_call",
          "--dest=org.kde.KIO",
          "/KIO/kioslave",
          "org.kde.KIO.kioslave.reparseConfiguration"
        ]);
      } else {
        cmdList.add(
          ["gsettings", "set", "org.gnome.system.proxy", "mode", "none"],
        );
      }
      for (final cmd in cmdList) {
        await Process.run(cmd[0], cmd.sublist(1), runInShell: true);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  File get _macosStateFile =>
      File(join(Directory.systemTemp.path, _macosStateFileName));

  Future<ProcessResult> _runNetworksetup(List<String> args) {
    return Process.run(
      _macosNetworksetupPath,
      args,
      environment: _macosLocaleEnv,
    ).timeout(const Duration(seconds: 3));
  }

  static bool _isExcludedMacosServiceName(String name) {
    final lower = name.trim().toLowerCase();
    if (lower.isEmpty) return true;
    return _macosExcludedServiceKeywords.any(lower.contains);
  }

  static bool _isExcludedMacosHardware(String hardwarePort, String device) {
    final trimmedDevice = device.trim();
    if (trimmedDevice.isEmpty) return true;
    final lowerDevice = trimmedDevice.toLowerCase();
    if (_macosVirtualDevicePrefixes.any(lowerDevice.startsWith)) {
      return true;
    }
    final trimmedPort = hardwarePort.trim();
    final lowerPort = trimmedPort.toLowerCase();
    if (lowerPort.contains("vpn") || _bundleIdRegex.hasMatch(trimmedPort)) {
      return true;
    }
    return false;
  }

  /// 解析 `networksetup -listnetworkserviceorder` 输出，仅保留启用的物理网卡服务，
  /// 跳过禁用服务、空设备以及 Surge / Shadowrocket 等 VPN 虚拟网络扩展服务。
  static List<String> parseMacosHardwareServices(String output) {
    final services = <String>[];
    final seen = <String>{};
    String? pendingService;
    var pendingDisabled = false;

    for (final rawLine in output.split("\n")) {
      final line = rawLine.trim();
      if (line.isEmpty) {
        pendingService = null;
        pendingDisabled = false;
        continue;
      }
      final headerMatch = _serviceHeaderRegex.firstMatch(line);
      if (headerMatch != null) {
        pendingDisabled = headerMatch.group(1) == "*";
        pendingService = headerMatch.group(2)?.trim();
        continue;
      }
      if (pendingService == null) continue;
      final hwMatch = _hardwarePortRegex.firstMatch(line);
      if (hwMatch != null) {
        final serviceName = pendingService;
        final isDisabled = pendingDisabled;
        pendingService = null;
        pendingDisabled = false;
        if (isDisabled) continue;
        final hardwarePort = hwMatch.group(1) ?? "";
        final device = hwMatch.group(2) ?? "";
        if (_isExcludedMacosHardware(hardwarePort, device)) continue;
        if (_isExcludedMacosServiceName(serviceName)) continue;
        if (seen.add(serviceName)) {
          services.add(serviceName);
        }
      }
    }
    return services;
  }

  static MacosProxyEndpoint? parseMacosProxyEndpoint(String output) {
    var enabled = false;
    var server = "";
    var port = 0;
    var sawField = false;

    for (final rawLine in output.split("\n")) {
      final line = rawLine.trim();
      if (line.startsWith("Enabled:")) {
        sawField = true;
        enabled = line.substring("Enabled:".length).trim().toLowerCase() ==
            "yes";
      } else if (line.startsWith("Server:")) {
        sawField = true;
        server = line.substring("Server:".length).trim();
      } else if (line.startsWith("Port:")) {
        sawField = true;
        port = int.tryParse(line.substring("Port:".length).trim()) ?? 0;
      }
    }
    if (!sawField) return null;
    return MacosProxyEndpoint(
      enabled: enabled,
      server: server,
      port: port,
    );
  }

  static List<String> _buildMacosBypassDomains(List<String> bypassDomain) {
    final result = <String>[];
    final seen = <String>{};
    for (final item in bypassDomain) {
      final trimmed = item.trim();
      if (trimmed.isNotEmpty && seen.add(trimmed)) {
        result.add(trimmed);
      }
    }
    // 始终保留本机回环地址直连，避免本地 OAuth 登录回调（如 127.0.0.1）被代理劫持
    for (final requiredEntry in const ["127.0.0.1", "localhost", "[::1]"]) {
      if (seen.add(requiredEntry)) {
        result.add(requiredEntry);
      }
    }
    return result;
  }

  Future<void> _saveMacosManagedState(int port, Set<String> services) async {
    try {
      await _macosStateFile.writeAsString(
        jsonEncode(<String, Object>{
          "port": port,
          "services": services.toList(),
        }),
        flush: true,
      );
    } catch (_) {}
  }

  Future<_MacosManagedProxyState?> _readMacosManagedState() async {
    if (_managedMacosPort != null) {
      return _MacosManagedProxyState(
        port: _managedMacosPort!,
        services: _managedMacosServices.toList(),
      );
    }
    try {
      final file = _macosStateFile;
      if (!await file.exists()) return null;
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return null;
      final port = decoded["port"];
      if (port is! int || port <= 0) return null;
      final rawServices = decoded["services"];
      final services = rawServices is List
          ? rawServices.whereType<String>().where((s) => s.isNotEmpty).toList()
          : const <String>[];
      return _MacosManagedProxyState(port: port, services: services);
    } catch (_) {
      return null;
    }
  }

  Future<void> _clearMacosManagedState() async {
    _managedMacosPort = null;
    _managedMacosServices.clear();
    try {
      final file = _macosStateFile;
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }

  Future<MacosProxyEndpoint?> _getMacosProxyEndpoint(
    String service,
    String queryFlag,
  ) async {
    try {
      final res = await _runNetworksetup([queryFlag, service]);
      if (res.exitCode != 0) return null;
      return parseMacosProxyEndpoint(res.stdout.toString());
    } catch (_) {
      return null;
    }
  }

  Future<bool> _startProxyWithMacos(int port, List<String> bypassDomain) async {
    try {
      final devices = await _getNetworkDeviceListWithMacos();
      if (devices.isEmpty) return false;

      final effectiveBypass = _buildMacosBypassDomains(bypassDomain);
      final appliedServices = <String>{};

      for (final dev in devices) {
        final webRes = await _runNetworksetup(["-setwebproxy", dev, url, "$port"]);
        final secRes = await _runNetworksetup(
          ["-setsecurewebproxy", dev, url, "$port"],
        );
        final socksRes = await _runNetworksetup(
          ["-setsocksfirewallproxy", dev, url, "$port"],
        );
        await _runNetworksetup(
          ["-setproxybypassdomains", dev, ...effectiveBypass],
        );
        if (webRes.exitCode == 0 ||
            secRes.exitCode == 0 ||
            socksRes.exitCode == 0) {
          appliedServices.add(dev);
        }
      }

      if (appliedServices.isNotEmpty) {
        _managedMacosPort = port;
        _managedMacosServices
          ..clear()
          ..addAll(appliedServices);
        await _saveMacosManagedState(port, _managedMacosServices);
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _stopProxyWithMacos() async {
    try {
      final managed = await _readMacosManagedState();
      // 本软件未设置过系统代理时，绝不触碰系统网络配置，避免误伤 Surge 等其他工具
      if (managed == null) {
        return true;
      }

      final currentDevices = await _getNetworkDeviceListWithMacos();
      final targets = <String>{
        ...currentDevices,
        ...managed.services.where((s) => !_isExcludedMacosServiceName(s)),
      };

      for (final dev in targets) {
        final web = await _getMacosProxyEndpoint(dev, "-getwebproxy");
        final sec = await _getMacosProxyEndpoint(dev, "-getsecurewebproxy");
        final socks = await _getMacosProxyEndpoint(
          dev,
          "-getsocksfirewallproxy",
        );

        var clearedAny = false;
        var hasOtherActiveProxy = false;

        if (web != null && web.enabled) {
          if (web.matches(url, managed.port)) {
            await _runNetworksetup(["-setwebproxystate", dev, "off"]);
            clearedAny = true;
          } else {
            hasOtherActiveProxy = true;
          }
        }
        if (sec != null && sec.enabled) {
          if (sec.matches(url, managed.port)) {
            await _runNetworksetup(["-setsecurewebproxystate", dev, "off"]);
            clearedAny = true;
          } else {
            hasOtherActiveProxy = true;
          }
        }
        if (socks != null && socks.enabled) {
          if (socks.matches(url, managed.port)) {
            await _runNetworksetup(["-setsocksfirewallproxystate", dev, "off"]);
            clearedAny = true;
          } else {
            hasOtherActiveProxy = true;
          }
        }

        // 仅当清除了本软件代理且该网卡上没有其他工具（如 Surge）的代理在运行，才清空忽略名单
        if (clearedAny && !hasOtherActiveProxy) {
          await _runNetworksetup(["-setproxybypassdomains", dev, "Empty"]);
        }
      }

      await _clearMacosManagedState();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<List<String>> _getNetworkDeviceListWithMacos() async {
    final orderRes = await _runNetworksetup(["-listnetworkserviceorder"]);
    if (orderRes.exitCode == 0) {
      return parseMacosHardwareServices(orderRes.stdout.toString());
    }

    final fallbackRes = await _runNetworksetup(["-listallnetworkservices"]);
    if (fallbackRes.exitCode != 0) return const <String>[];
    final services = <String>[];
    final seen = <String>{};
    for (final rawLine in fallbackRes.stdout.toString().split("\n")) {
      final line = rawLine.trim();
      if (line.isEmpty ||
          line.contains("*") ||
          line.startsWith("An asterisk")) {
        continue;
      }
      if (_isExcludedMacosServiceName(line)) continue;
      if (seen.add(line)) {
        services.add(line);
      }
    }
    return services;
  }
}

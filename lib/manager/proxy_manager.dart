import 'dart:async';

import 'package:bett_box/common/print.dart';
import 'package:bett_box/common/proxy.dart';
import 'package:bett_box/common/system.dart';
import 'package:bett_box/models/models.dart';
import 'package:bett_box/providers/state.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ProxyManager extends ConsumerStatefulWidget {
  final Widget child;

  const ProxyManager({super.key, required this.child});

  @override
  ConsumerState createState() => _ProxyManagerState();
}

class _ProxyManagerState extends ConsumerState<ProxyManager> {
  bool _proxyApplied = false;
  bool _didInitialMacosCleanup = false;

  void _updateProxy(ProxyState proxyState) {
    final isStart = proxyState.isStart;
    final systemProxy = proxyState.systemProxy;
    final port = proxyState.port;
    if (isStart && systemProxy) {
      _proxyApplied = true;
      unawaited(
        proxy?.startProxy(port, proxyState.bypassDomain).then(
          (ok) {
            if (ok == false) {
              commonPrint.warn('Set system proxy failed', module: 'System');
            }
          },
          onError: (Object e) =>
              commonPrint.warn('Set system proxy failed: $e', module: 'System'),
        ),
      );
      return;
    }

    if (_proxyApplied) {
      _proxyApplied = false;
      unawaited(proxy?.stopProxy());
      return;
    }

    // 仅在 macOS 首次启动时检查并清理上一次异常强退遗留在本软件端口的孤儿代理；
    // 若不存在本软件状态文件或系统代理属于 Surge 等其他工具，stopProxy 内部会直接跳过。
    if (system.isMacOS && !_didInitialMacosCleanup) {
      _didInitialMacosCleanup = true;
      unawaited(proxy?.stopProxy());
    }
  }

  @override
  void initState() {
    super.initState();
    ref.listenManual(proxyStateProvider, (prev, next) {
      if (prev != next) {
        _updateProxy(next);
      }
    }, fireImmediately: true);
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}

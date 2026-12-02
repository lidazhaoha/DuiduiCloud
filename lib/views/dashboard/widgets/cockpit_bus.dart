import 'package:flutter/foundation.dart';

/// 驾驶舱跨卡片追踪指令
class CockpitTraceCommand {
  final String target;
  final bool ruleMode;
  final int seq;

  const CockpitTraceCommand({
    required this.target,
    required this.ruleMode,
    required this.seq,
  });
}

/// 驾驶舱内部轻量联动总线：连接解锁矩阵 / Claude 监测 / 路由追踪三张大卡
class CockpitBus {
  CockpitBus._();

  static final ValueNotifier<String?> claudeExitIp = ValueNotifier<String?>(
    null,
  );
  static final ValueNotifier<CockpitTraceCommand?> traceCommand =
      ValueNotifier<CockpitTraceCommand?>(null);
  static int _seq = 0;

  static void setClaudeExitIp(String? ip) {
    final clean = ip?.trim();
    final next = (clean != null && clean.isNotEmpty) ? clean : null;
    if (claudeExitIp.value != next) {
      claudeExitIp.value = next;
    }
  }

  static void requestTrace(String target, {bool ruleMode = false}) {
    final clean = target.trim();
    if (clean.isEmpty) return;
    _seq++;
    traceCommand.value = CockpitTraceCommand(
      target: clean,
      ruleMode: ruleMode,
      seq: _seq,
    );
  }
}

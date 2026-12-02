import 'dart:async';

import 'package:bett_box/clash/clash.dart';
import 'package:bett_box/common/common.dart';
import 'package:bett_box/enum/enum.dart';
import 'package:bett_box/models/models.dart';
import 'package:bett_box/pages/toolbox/route_trace.dart';
import 'package:bett_box/pages/toolbox/traceroute.dart';
import 'package:bett_box/widgets/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

enum _TraceCardMode { hops, rules }

/// 首页嵌入式「极光路由追踪大卡」：同时支持网络跃点 Traceroute 与 Clash 分流规则命中追踪
class DashboardTracerouteCard extends ConsumerStatefulWidget {
  const DashboardTracerouteCard({super.key});

  @override
  ConsumerState<DashboardTracerouteCard> createState() =>
      _DashboardTracerouteCardState();
}

class _DashboardTracerouteCardState
    extends ConsumerState<DashboardTracerouteCard>
    with AppMessageListener {
  static const _quickTargets = [
    'claude.ai',
    'chatgpt.com',
    '1.1.1.1',
    '8.8.8.8',
    '223.5.5.5',
  ];

  final _controller = TextEditingController(text: 'claude.ai');
  _TraceCardMode _mode = _TraceCardMode.hops;

  // 跃点追踪状态
  final _geo = <String, String>{};
  final _seen = <String>{};
  final _queue = <String>[];
  TracerouteState? _traceState;
  int _session = 0;
  bool _running = false;
  bool _lookingUp = false;

  // 规则追踪状态
  RouteTraceResult? _ruleResult;
  bool _ruleLoading = false;

  @override
  void initState() {
    super.initState();
    clashMessage.addListener(this);
  }

  @override
  void dispose() {
    clashMessage.removeListener(this);
    _controller.dispose();
    if (_running) {
      unawaited(clashCore.cancelTraceroute());
    }
    super.dispose();
  }

  String _formatGeo(IpInfo info) {
    final place = <String>[];
    for (final item in [info.country, info.province, info.city]) {
      if (item != null && item.isNotEmpty && !place.contains(item)) {
        place.add(item);
      }
    }
    final org = info.isp ?? info.asName ?? '';
    return [
      if (place.isNotEmpty) place.join(' '),
      if (info.asn case final asn? when asn.isNotEmpty) asn,
      if (org.isNotEmpty) org,
    ].join(' · ');
  }

  void _lookupHops(List<TracerouteHop> hops) {
    for (final hop in hops) {
      if (hop.addrs.isEmpty) continue;
      final ip = hop.addrs.first;
      if (!_seen.add(ip)) continue;
      if (utils.classifyIp(ip) != IpCategory.public) continue;
      _queue.add(ip);
    }
    unawaited(_drainLookups());
  }

  Future<void> _drainLookups() async {
    if (_lookingUp) return;
    _lookingUp = true;
    try {
      while (_queue.isNotEmpty && mounted) {
        final ip = _queue.removeAt(0);
        final res = await request.queryIpDetail(ip);
        if (!mounted) return;
        if (res.data case final info? when !res.isError) {
          final text = _formatGeo(info);
          if (text.isNotEmpty) setState(() => _geo[ip] = text);
        }
      }
    } finally {
      _lookingUp = false;
    }
  }

  @override
  void onTraceroute(TracerouteState state) {
    if (!mounted || !_running) return;
    if (_session == 0) _session = state.session;
    if (state.session != _session) return;
    setState(() => _traceState = state);
    _lookupHops(state.hops);
  }

  Future<void> _startHops(String rawTarget) async {
    final target = rawTarget.trim();
    if (target.isEmpty || target.contains(' ') || _running) return;
    FocusScope.of(context).unfocus();
    _queue.clear();
    _seen.removeWhere((ip) => !_geo.containsKey(ip));
    const options = TracerouteOptions(count: 3);
    setState(() {
      _running = true;
      _session = 0;
      _traceState = TracerouteState(target: target, count: options.count);
    });
    TracerouteState? result;
    try {
      result = await clashCore.startTraceroute(
        target: target,
        options: options,
      );
    } catch (_) {
      result = null;
    }
    if (!mounted) return;
    final finished =
        result ??
        _traceState?.copyWith(phase: LocalPingPhase.done, error: 'network');
    setState(() {
      _running = false;
      _traceState = finished;
    });
    if (result != null) _lookupHops(result.hops);
  }

  Future<void> _stopHops() async {
    await clashCore.cancelTraceroute();
  }

  Future<void> _startRuleTrace(String rawTarget) async {
    final target = rawTarget.trim();
    if (target.isEmpty || _ruleLoading) return;
    FocusScope.of(context).unfocus();
    setState(() => _ruleLoading = true);
    final result = await clashCore.routeTrace(
      target: target,
      network: 'tcp',
      port: 443,
    );
    if (!mounted) return;
    setState(() {
      _ruleLoading = false;
      _ruleResult = result;
    });
  }

  void _triggerRun([String? preset]) {
    if (preset != null) {
      _controller.text = preset;
    }
    final target = _controller.text.trim();
    if (target.isEmpty) return;
    if (_mode == _TraceCardMode.hops) {
      if (_running) {
        unawaited(_stopHops());
      } else {
        unawaited(_startHops(target));
      }
    } else {
      unawaited(_startRuleTrace(target));
    }
  }

  Color _latencyColor(double ms) {
    if (ms <= 0) return const Color(0xFF94A3B8);
    if (ms < 60) return duiduiMintNeon;
    if (ms < 160) return const Color(0xFF67C2CF);
    if (ms < 280) return const Color(0xFFFBBF24);
    return const Color(0xFFFF5C8A);
  }

  Widget _buildModeTab(
    BuildContext context, {
    required _TraceCardMode value,
    required String label,
    required bool isDark,
  }) {
    final active = _mode == value;
    return GestureDetector(
      onTap: () => setState(() => _mode = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          color: active
              ? (isDark
                    ? duiduiMintNeon.withValues(alpha: 0.18)
                    : duiduiSakuraPink.withValues(alpha: 0.16))
              : Colors.transparent,
          border: Border.all(
            color: active
                ? (isDark
                      ? duiduiMintNeon.withValues(alpha: 0.55)
                      : duiduiSakuraPink.withValues(alpha: 0.45))
                : Colors.transparent,
          ),
        ),
        child: Text(
          label,
          style: context.textTheme.labelSmall?.copyWith(
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active
                ? (isDark ? duiduiMintGlow : duiduiBerryPink)
                : context.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }

  Widget _buildHopsBody(BuildContext context, bool isDark) {
    final state = _traceState;
    if (state == null) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 14),
        decoration: BoxDecoration(
          color: isDark ? const Color(0x660A0F1E) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          '点上方快捷目标（如 claude.ai / 1.1.1.1）或输入任意域名 / IP，实时追踪网络跃点、延迟与运营商线路。',
          style: context.textTheme.bodySmall?.copyWith(
            color: context.colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    if (state.hasError) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0x22FF4D6D),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0x55FF4D6D)),
        ),
        child: Text(
          '追踪失败：${state.error}',
          style: context.textTheme.bodySmall?.copyWith(
            color: const Color(0xFFFF8FA3),
          ),
        ),
      );
    }

    final hops = state.hops;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0x7A090E1C) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black.withValues(alpha: 0.06),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 9, 12, 7),
            child: Row(
              children: [
                Text(
                  '目标 ${state.target}${state.address.isNotEmpty && state.address != state.target ? ' (${state.address})' : ''}',
                  style: context.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.9)
                        : const Color(0xFF1E293B),
                  ),
                ),
                const Spacer(),
                Text(
                  _running
                      ? '探测中 · 第 ${state.round}/${state.count} 轮'
                      : '共 ${hops.length} 跳 · ${state.reached > 0 ? '已到达' : '完成'}',
                  style: context.textTheme.labelSmall?.copyWith(
                    color: _running
                        ? duiduiMintGlow
                        : context.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Divider(
            height: 1,
            color: isDark
                ? Colors.white.withValues(alpha: 0.07)
                : Colors.black.withValues(alpha: 0.06),
          ),
          if (hops.isEmpty)
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                '正在解析目标并发送 ICMP 探测包…',
                style: context.textTheme.bodySmall?.copyWith(
                  color: context.colorScheme.onSurfaceVariant,
                ),
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 230),
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(vertical: 4),
                itemCount: hops.length,
                separatorBuilder: (_, _) => Divider(
                  height: 1,
                  indent: 12,
                  endIndent: 12,
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.05)
                      : Colors.black.withValues(alpha: 0.04),
                ),
                itemBuilder: (_, index) {
                  final hop = hops[index];
                  final ip = hop.addrs.isNotEmpty ? hop.addrs.first : '';
                  final isPrivate =
                      ip.isNotEmpty && utils.classifyIp(ip) != IpCategory.public;
                  final geoText = ip.isEmpty
                      ? (hop.sent == 0 && _running ? '探测中…' : '无响应 (*)')
                      : (isPrivate ? '内网 / 局域网网关' : (_geo[ip] ?? '查询归属地中…'));
                  final avgMs = hop.avg;
                  final lossPct = (hop.loss * 100).round();
                  final latColor = _latencyColor(avgMs);
                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 24,
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.07)
                                : Colors.black.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '${hop.ttl}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: context.colorScheme.onSurfaceVariant,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 132,
                          child: Text(
                            ip.isNotEmpty ? ip : '* * *',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: ip.isNotEmpty
                                  ? null
                                  : context.colorScheme.onSurfaceVariant
                                        .withValues(alpha: 0.55),
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            geoText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.textTheme.labelSmall?.copyWith(
                              color: context.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (lossPct > 0) ...[
                          Text(
                            '$lossPct%丢',
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: Color(0xFFFF6B81),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        SizedBox(
                          width: 58,
                          child: Text(
                            avgMs > 0 ? '${avgMs.toStringAsFixed(1)}ms' : '—',
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: latColor,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildRuleBody(BuildContext context, bool isDark) {
    final res = _ruleResult;
    if (_ruleLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    if (res == null) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 14),
        decoration: BoxDecoration(
          color: isDark ? const Color(0x660A0F1E) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          '输入任意域名（如 claude.ai / chatgpt.com），立刻查出命中了哪条分流规则、走哪个策略组与最终出站节点。',
          style: context.textTheme.bodySmall?.copyWith(
            color: context.colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }
    if (res.error.isNotEmpty) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0x22FF4D6D),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          '规则追踪失败：${res.error}',
          style: context.textTheme.bodySmall?.copyWith(
            color: const Color(0xFFFF8FA3),
          ),
        ),
      );
    }

    final matched = res.matched;
    final chainNames = res.chains.map((c) => c.name).toList();
    final finalOutbound = chainNames.isNotEmpty
        ? chainNames.last
        : (res.fallbackDirect ? 'DIRECT' : '—');
    final ruleLabel = matched != null
        ? '${matched.type}${matched.payload.isNotEmpty ? ', ${matched.payload}' : ''} → ${matched.adapter}'
        : '默认兜底 (${res.mode})';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0x7A090E1C) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black.withValues(alpha: 0.06),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _chainChip(
                context,
                text: res.host.isNotEmpty ? res.host : res.target,
                color: const Color(0xFF67C2CF),
                isDark: isDark,
              ),
              Icon(
                Icons.arrow_forward_rounded,
                size: 14,
                color: context.colorScheme.onSurfaceVariant,
              ),
              for (int i = 0; i < chainNames.length; i++) ...[
                _chainChip(
                  context,
                  text: chainNames[i],
                  color: i == chainNames.length - 1
                      ? duiduiMintNeon
                      : duiduiSakuraPink,
                  isDark: isDark,
                ),
                if (i != chainNames.length - 1)
                  Icon(
                    Icons.arrow_forward_rounded,
                    size: 14,
                    color: context.colorScheme.onSurfaceVariant,
                  ),
              ],
              if (chainNames.isEmpty)
                _chainChip(
                  context,
                  text: finalOutbound,
                  color: duiduiMintNeon,
                  isDark: isDark,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '命中规则：$ruleLabel',
            style: context.textTheme.bodySmall?.copyWith(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.85)
                  : const Color(0xFF334155),
            ),
          ),
          if (res.resolvedIps.isNotEmpty || res.dstIp.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'DNS 解析：${res.resolvedIps.isNotEmpty ? res.resolvedIps.take(3).join(', ') : res.dstIp}  ·  匹配耗时 ${res.matchTime.toStringAsFixed(2)}ms',
              style: context.textTheme.labelSmall?.copyWith(
                color: context.colorScheme.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _chainChip(
    BuildContext context, {
    required String text,
    required Color color,
    required bool isDark,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.18 : 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: isDark ? color : color.darken(25),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.colorScheme.brightness == Brightness.dark;
    final busy = _mode == _TraceCardMode.hops ? _running : _ruleLoading;

    return CommonCard(
      radius: 22,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 标题 + 模式切换 + 全屏入口
            Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(9),
                    gradient: const LinearGradient(
                      colors: [Color(0xFF14B8A6), duiduiMintNeon],
                    ),
                  ),
                  child: const Icon(
                    Icons.route_rounded,
                    size: 16,
                    color: Color(0xFF06201C),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '路由追踪',
                  style: context.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0x88090E1C)
                        : Colors.black.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildModeTab(
                        context,
                        value: _TraceCardMode.hops,
                        label: '网络跃点',
                        isDark: isDark,
                      ),
                      _buildModeTab(
                        context,
                        value: _TraceCardMode.rules,
                        label: '分流规则',
                        isDark: isDark,
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: '打开完整页面',
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    if (_mode == _TraceCardMode.hops) {
                      BaseNavigator.push(context, const TraceroutePage());
                    } else {
                      BaseNavigator.push(
                        context,
                        RouteTracePage(initialTarget: _controller.text.trim()),
                      );
                    }
                  },
                  icon: const AppIcon(Icons.open_in_full_rounded, size: 17),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // 输入框 + 开始按钮
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 38,
                    child: TextField(
                      controller: _controller,
                      onSubmitted: (_) => _triggerRun(),
                      style: context.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        hintText: '输入目标域名或 IP（如 claude.ai / 1.1.1.1）',
                        filled: true,
                        fillColor: isDark
                            ? const Color(0x990A0F1E)
                            : const Color(0xFFF1F5F9),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.1)
                                : Colors.black.withValues(alpha: 0.08),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.1)
                                : Colors.black.withValues(alpha: 0.08),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    gradient: LinearGradient(
                      colors: _running && _mode == _TraceCardMode.hops
                          ? const [Color(0xFFFF6B81), Color(0xFFE11D48)]
                          : const [Color(0xFF14B8A6), duiduiMintNeon],
                    ),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: _triggerRun,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 9,
                        ),
                        child: Text(
                          _mode == _TraceCardMode.hops
                              ? (_running ? '停止' : '开始追踪')
                              : (busy ? '查询中' : '查规则'),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: _running && _mode == _TraceCardMode.hops
                                ? Colors.white
                                : const Color(0xFF06201C),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            // 快捷目标胶囊
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final t in _quickTargets)
                  InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () {
                      if (_running && _mode == _TraceCardMode.hops) return;
                      _triggerRun(t);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.06)
                            : Colors.black.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.09)
                              : Colors.black.withValues(alpha: 0.06),
                        ),
                      ),
                      child: Text(
                        t,
                        style: context.textTheme.labelSmall?.copyWith(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (_mode == _TraceCardMode.hops)
              _buildHopsBody(context, isDark)
            else
              _buildRuleBody(context, isDark),
          ],
        ),
      ),
    );
  }
}

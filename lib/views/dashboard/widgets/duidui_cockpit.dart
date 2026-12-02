import 'dart:async';

import 'package:bett_box/clash/clash.dart';
import 'package:bett_box/common/common.dart';
import 'package:bett_box/enum/enum.dart';
import 'package:bett_box/models/models.dart';
import 'package:bett_box/pages/speed_test.dart';
import 'package:bett_box/providers/providers.dart';
import 'package:bett_box/state.dart';
import 'package:bett_box/views/proxies/common.dart';
import 'package:bett_box/widgets/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'claude_monitor_card.dart';
import 'dashboard_traceroute_card.dart';
import 'profile_info.dart';
import 'quick_options.dart';

/// 怼怼云 2.0 极简暗夜极光驾驶舱：
/// 第 1 排：全宽双极光网速大卡 + 底栏四项核心指标（总流量 / 活跃连接 / 出口 IP / 运行时长）
/// 第 2 排：左「极速控制中心（分段模式 + 发光系统代理/TUN）」 + 右「怼怼云 · 订阅与节点秒切」
/// 第 3 排：ip.net.coffee 同款「Claude AI 出口与纯净度监测」大卡
/// 第 4 排：首页嵌入式「极光路由追踪（网络跃点 + 分流规则双模）」大卡
class DuiduiDashboardCockpit extends StatelessWidget {
  const DuiduiDashboardCockpit({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, box) {
        final wide = box.maxWidth >= 700;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _DuiduiHeroTrafficCard(),
            const SizedBox(height: 14),
            if (wide)
              const IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(flex: 10, child: _QuickControlCard()),
                    SizedBox(width: 14),
                    Expanded(flex: 13, child: _QuickNodeSwitchCard()),
                  ],
                ),
              )
            else
              const Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _QuickControlCard(),
                  SizedBox(height: 14),
                  _QuickNodeSwitchCard(),
                ],
              ),
            const SizedBox(height: 14),
            const ClaudeMonitorCard(),
            const SizedBox(height: 14),
            const DashboardTracerouteCard(),
          ],
        );
      },
    );
  }
}

class _DuiduiHeroTrafficCard extends ConsumerStatefulWidget {
  const _DuiduiHeroTrafficCard();

  @override
  ConsumerState<_DuiduiHeroTrafficCard> createState() =>
      _DuiduiHeroTrafficCardState();
}

class _DuiduiHeroTrafficCardState
    extends ConsumerState<_DuiduiHeroTrafficCard> {
  static const _initPoints = [Point(0, 0), Point(1, 0), Point(2, 0)];

  int _connections = 0;
  bool _fetchingConn = false;

  @override
  void initState() {
    super.initState();
    dashboardRefreshManager.tick2s.addListener(_pollConnections);
    unawaited(_pollConnections());
  }

  @override
  void dispose() {
    dashboardRefreshManager.tick2s.removeListener(_pollConnections);
    super.dispose();
  }

  Future<void> _pollConnections() async {
    if (!mounted || _fetchingConn) return;
    if (!TickerMode.getValuesNotifier(context).value.enabled) return;
    _fetchingConn = true;
    try {
      final summary = await clashCore.getConnectionsSummary();
      if (mounted && summary.total != _connections) {
        setState(() => _connections = summary.total);
      }
    } catch (_) {
    } finally {
      _fetchingConn = false;
    }
  }

  List<Point> _downPoints(List<Traffic> list) {
    if (list.isEmpty) return _initPoints;
    return List<Point>.generate(list.length + 2, (i) {
      if (i < 2) return Point(i.toDouble(), 0);
      return Point(i.toDouble(), list[i - 2].down.value.toDouble());
    }, growable: false);
  }

  List<Point> _upPoints(List<Traffic> list) {
    if (list.isEmpty) return _initPoints;
    return List<Point>.generate(list.length + 2, (i) {
      if (i < 2) return Point(i.toDouble(), 0);
      return Point(i.toDouble(), list[i - 2].up.value.toDouble());
    }, growable: false);
  }

  TrafficValue _peakDown(List<Traffic> list) {
    var peak = 0;
    for (final t in list) {
      if (t.down.value > peak) peak = t.down.value;
    }
    return TrafficValue(value: peak);
  }

  String _formatRunTime(int? ms) {
    if (ms == null) return '待机中';
    final totalSec = ms ~/ 1000;
    final h = (totalSec ~/ 3600).clamp(0, 999);
    final m = (totalSec % 3600) ~/ 60;
    final s = totalSec % 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  Widget _glowDot(Color color, {double size = 7}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.65),
            blurRadius: 7,
            spreadRadius: 1,
          ),
        ],
      ),
    );
  }

  Widget _statCell(
    BuildContext context, {
    required String label,
    required String value,
    required bool isDark,
    VoidCallback? onTap,
  }) {
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.textTheme.labelSmall?.copyWith(
            fontSize: 11,
            color: isDark
                ? Colors.white.withValues(alpha: 0.50)
                : const Color(0xFF64748B),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: isDark ? Colors.white : const Color(0xFF0F172A),
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
    if (onTap == null) return content;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
        child: content,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.colorScheme.brightness == Brightness.dark;
    final downAccent = isDark ? duiduiMintGlow : const Color(0xFF0D9488);
    final lineDown = isDark ? duiduiMintNeon : const Color(0xFF14B8A6);
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.13)
        : duiduiSakuraPink.withValues(alpha: 0.22);

    return CommonCard(
      radius: 24,
      onPressed: () => BaseNavigator.push(context, const SpeedTestPage()),
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF101627) : Colors.white,
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(-0.88, -0.82),
                  radius: 1.25,
                  stops: const [0.0, 0.45, 1.0],
                  colors: isDark
                      ? [
                          duiduiBerryPink.withValues(alpha: 0.42),
                          duiduiSakuraPink.withValues(alpha: 0.14),
                          Colors.transparent,
                        ]
                      : [
                          duiduiSakuraPink.withValues(alpha: 0.14),
                          duiduiSakuraPink.withValues(alpha: 0.04),
                          Colors.transparent,
                        ],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0.92, 0.85),
                  radius: 1.22,
                  stops: const [0.0, 0.48, 1.0],
                  colors: isDark
                      ? [
                          duiduiMintNeon.withValues(alpha: 0.30),
                          const Color(0xFF0E8F85).withValues(alpha: 0.12),
                          Colors.transparent,
                        ]
                      : [
                          const Color(0xFF14B8A6).withValues(alpha: 0.13),
                          const Color(0xFF67C2CF).withValues(alpha: 0.04),
                          Colors.transparent,
                        ],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: borderColor, width: 1),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
            child: ValueListenableBuilder<int>(
              valueListenable: dashboardRefreshManager.tick1s,
              builder: (_, _, _) {
                final traffics = ref.read(trafficsProvider).list;
                final last = traffics.isNotEmpty ? traffics.last : Traffic();
                final peak = _peakDown(traffics);
                final total = ref.read(totalTrafficProvider);
                final sumTraffic = TrafficValue(
                  value: total.up.value + total.down.value,
                );
                final runTime = ref.read(runTimeProvider);

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _glowDot(lineDown, size: 7.5),
                                  const SizedBox(width: 7),
                                  Text(
                                    '实时下行',
                                    style: context.textTheme.labelMedium
                                        ?.copyWith(
                                          color: isDark
                                              ? Colors.white.withValues(
                                                  alpha: 0.72,
                                                )
                                              : const Color(0xFF475569),
                                        ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Text(
                                    last.down.showValue,
                                    style: TextStyle(
                                      fontSize: 38,
                                      fontWeight: FontWeight.w800,
                                      height: 1.0,
                                      letterSpacing: -0.8,
                                      color: downAccent,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                      shadows: isDark
                                          ? [
                                              Shadow(
                                                color: duiduiMintNeon
                                                    .withValues(alpha: 0.45),
                                                blurRadius: 16,
                                              ),
                                            ]
                                          : null,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '${last.down.showUnit}/s',
                                    style: context.textTheme.titleSmall
                                        ?.copyWith(
                                          color: isDark
                                              ? Colors.white.withValues(
                                                  alpha: 0.75,
                                                )
                                              : const Color(0xFF64748B),
                                          fontWeight: FontWeight.w600,
                                        ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xB8090D1A)
                                    : Colors.white.withValues(alpha: 0.85),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: isDark
                                      ? Colors.white.withValues(alpha: 0.12)
                                      : duiduiSakuraPink.withValues(
                                          alpha: 0.25,
                                        ),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _glowDot(duiduiSakuraPink, size: 6.5),
                                  const SizedBox(width: 6),
                                  Text(
                                    '上行 ${last.up.showValue} ${last.up.showUnit}/s',
                                    style: context.textTheme.labelSmall
                                        ?.copyWith(
                                          fontWeight: FontWeight.w600,
                                          color: isDark
                                              ? Colors.white.withValues(
                                                  alpha: 0.92,
                                                )
                                              : const Color(0xFF1E293B),
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '峰值 ${peak.showValue} ${peak.showUnit}/s',
                              style: context.textTheme.labelSmall?.copyWith(
                                fontSize: 11,
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.48)
                                    : const Color(0xFF64748B),
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 82,
                      child: AuroraDualLineChart(
                        downPoints: _downPoints(traffics),
                        upPoints: _upPoints(traffics),
                        downColor: lineDown,
                        upColor: duiduiSakuraPink,
                        isDark: isDark,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Divider(
                      height: 1,
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.09)
                          : Colors.black.withValues(alpha: 0.06),
                    ),
                    const SizedBox(height: 12),
                    ValueListenableBuilder<NetworkDetectionState>(
                      valueListenable: detectionState.state,
                      builder: (_, det, _) {
                        final ip = det.ipInfo;
                        final cc = ip?.countryCode ?? '';
                        final flag = cc.length == 2
                            ? '${utils.countryCodeToEmoji(cc)} '
                            : '';
                        final ipText = ip != null
                            ? '$flag${ip.ip}'
                            : (det.isLoading ? '检测中…' : '点击刷新');
                        return LayoutBuilder(
                          builder: (_, statsBox) {
                            final narrow = statsBox.maxWidth < 520;
                            final cellTraffic = _statCell(
                              context,
                              label: '本次累计流量',
                              value:
                                  '${sumTraffic.showValue} ${sumTraffic.showUnit}',
                              isDark: isDark,
                            );
                            final cellConn = _statCell(
                              context,
                              label: '活跃连接',
                              value: '$_connections 条',
                              isDark: isDark,
                            );
                            final cellIp = _statCell(
                              context,
                              label: '当前出口 IP（点按刷新）',
                              value: ipText,
                              isDark: isDark,
                              onTap: detectionState.manualRefresh,
                            );
                            final cellRun = _statCell(
                              context,
                              label: '运行时长',
                              value: _formatRunTime(runTime),
                              isDark: isDark,
                            );
                            if (narrow) {
                              return Column(
                                children: [
                                  Row(
                                    children: [
                                      Expanded(child: cellTraffic),
                                      const SizedBox(width: 12),
                                      Expanded(child: cellConn),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Expanded(child: cellIp),
                                      const SizedBox(width: 12),
                                      Expanded(child: cellRun),
                                    ],
                                  ),
                                ],
                              );
                            }
                            return Row(
                              children: [
                                Expanded(child: cellTraffic),
                                Expanded(child: cellConn),
                                Expanded(flex: 2, child: cellIp),
                                Expanded(child: cellRun),
                              ],
                            );
                          },
                        );
                      },
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// 极速控制中心：粉青分段出站模式条 + 磨砂发光系统代理 / TUN 开关按钮
class _QuickControlCard extends ConsumerWidget {
  const _QuickControlCard();

  Widget _modeSegment(
    BuildContext context, {
    required String label,
    required bool selected,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11),
            gradient: selected
                ? const LinearGradient(
                    colors: [Color(0xFFFF709E), duiduiBerryPink],
                  )
                : null,
            boxShadow: selected && isDark
                ? [
                    BoxShadow(
                      color: duiduiBerryPink.withValues(alpha: 0.42),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: context.textTheme.labelMedium?.copyWith(
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected
                  ? Colors.white
                  : context.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }

  Widget _toggleTile(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required bool active,
    required bool isDark,
    required VoidCallback onToggle,
    required VoidCallback onOptions,
  }) {
    final accent = active
        ? (isDark ? duiduiMintNeon : const Color(0xFF0D9488))
        : context.colorScheme.onSurfaceVariant;
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onToggle,
          onLongPress: onOptions,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: active
                  ? duiduiMintNeon.withValues(alpha: isDark ? 0.14 : 0.12)
                  : (isDark
                        ? const Color(0x880B1020)
                        : const Color(0xFFF1F5F9)),
              border: Border.all(
                color: active
                    ? duiduiMintNeon.withValues(alpha: isDark ? 0.55 : 0.45)
                    : (isDark
                          ? Colors.white.withValues(alpha: 0.08)
                          : Colors.black.withValues(alpha: 0.06)),
              ),
            ),
            child: Row(
              children: [
                Icon(icon, size: 18, color: accent),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: active
                              ? (isDark ? Colors.white : const Color(0xFF0F172A))
                              : null,
                        ),
                      ),
                      Text(
                        active ? '已开启' : subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.textTheme.labelSmall?.copyWith(
                          fontSize: 10.5,
                          color: active
                              ? (isDark
                                    ? duiduiMintGlow
                                    : const Color(0xFF0D9488))
                              : context.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: active
                        ? duiduiMintNeon
                        : context.colorScheme.onSurfaceVariant.withValues(
                            alpha: 0.35,
                          ),
                    boxShadow: active && isDark
                        ? [
                            BoxShadow(
                              color: duiduiMintNeon.withValues(alpha: 0.8),
                              blurRadius: 7,
                            ),
                          ]
                        : null,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = context.colorScheme.brightness == Brightness.dark;
    final currentMode = ref.watch(
      patchClashConfigProvider.select((s) => s.mode),
    );
    final systemProxy = ref.watch(
      networkSettingProvider.select((s) => s.systemProxy),
    );
    final tunEnable = ref.watch(
      patchClashConfigProvider.select((s) => s.tun.enable),
    );

    return CommonCard(
      radius: 22,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(
                  Icons.tune_rounded,
                  size: 18,
                  color: isDark ? duiduiSakuraPink : duiduiBerryPink,
                ),
                const SizedBox(width: 8),
                Text(
                  '快捷控制',
                  style: context.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                Text(
                  '长按进高级项',
                  style: context.textTheme.labelSmall?.copyWith(
                    fontSize: 10.5,
                    color: context.colorScheme.onSurfaceVariant.withValues(
                      alpha: 0.65,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // 粉青分段模式切换
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0x880A0F1E)
                    : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.07)
                      : Colors.black.withValues(alpha: 0.05),
                ),
              ),
              child: Row(
                children: [
                  _modeSegment(
                    context,
                    label: '规则',
                    selected: currentMode == Mode.rule,
                    isDark: isDark,
                    onTap: () =>
                        globalState.appController.changeMode(Mode.rule),
                  ),
                  _modeSegment(
                    context,
                    label: '全局',
                    selected: currentMode == Mode.global,
                    isDark: isDark,
                    onTap: () =>
                        globalState.appController.changeMode(Mode.global),
                  ),
                  _modeSegment(
                    context,
                    label: '直连',
                    selected: currentMode == Mode.direct,
                    isDark: isDark,
                    onTap: () =>
                        globalState.appController.changeMode(Mode.direct),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _toggleTile(
                  context,
                  title: '系统代理',
                  subtitle: '已关闭',
                  icon: Icons.public_rounded,
                  active: systemProxy,
                  isDark: isDark,
                  onToggle: () {
                    ref
                        .read(networkSettingProvider.notifier)
                        .updateState(
                          (state) => state.copyWith(systemProxy: !systemProxy),
                        );
                  },
                  onOptions: () => showSystemProxySheet(context),
                ),
                const SizedBox(width: 10),
                _toggleTile(
                  context,
                  title: 'TUN 网卡',
                  subtitle: '已关闭',
                  icon: Icons.shield_outlined,
                  active: tunEnable,
                  isDark: isDark,
                  onToggle: () {
                    ref
                        .read(patchClashConfigProvider.notifier)
                        .updateState(
                          (state) => state.copyWith.tun(enable: !tunEnable),
                        );
                  },
                  onOptions: () => showTunSheet(context),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 订阅与高频节点秒切卡片
class _QuickNodeSwitchCard extends ConsumerWidget {
  const _QuickNodeSwitchCard();

  Group? _pickPrimaryGroup(List<Group> groups) {
    for (final g in groups) {
      if (g.type == GroupType.Selector &&
          g.name.toUpperCase() != 'GLOBAL' &&
          g.all.isNotEmpty) {
        return g;
      }
    }
    for (final g in groups) {
      if (g.all.isNotEmpty) return g;
    }
    return null;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = context.colorScheme.brightness == Brightness.dark;
    final profile = ref.watch(currentProfileProvider);
    final groups = ref.watch(groupsProvider);
    final primaryGroup = _pickPrimaryGroup(groups);
    final selectedMap = ref.watch(selectedMapProvider);
    final selectedName = primaryGroup != null
        ? primaryGroup.getCurrentSelectedName(
            selectedMap[primaryGroup.name] ?? '',
          )
        : '';

    final visibleProxies = primaryGroup == null
        ? const <Proxy>[]
        : primaryGroup.all
              .where((p) {
                final u = p.name.toUpperCase();
                return u != 'DIRECT' && u != 'REJECT' && u != 'REJECT-DROP';
              })
              .take(8)
              .toList();

    return CommonCard(
      radius: 22,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  Icons.hub_rounded,
                  size: 18,
                  color: isDark ? duiduiMintNeon : const Color(0xFF0D9488),
                ),
                const SizedBox(width: 8),
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => showProfileSwitchSheet(context),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 2,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          (profile?.label?.isNotEmpty == true)
                              ? profile!.label!
                              : (profile?.id ?? '选择配置'),
                          style: context.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 2),
                        const Icon(Icons.keyboard_arrow_down_rounded, size: 17),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                if (primaryGroup != null)
                  IconButton(
                    tooltip: '测速当前节点组',
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      unawaited(
                        delayTest(
                          primaryGroup.all,
                          testUrl: primaryGroup.testUrl,
                          groupName: primaryGroup.name,
                        ),
                      );
                    },
                    icon: const AppIcon(Icons.speed_rounded, size: 17),
                  ),
                if (profile != null &&
                    (profile.type != ProfileType.file ||
                        profile.providerSubscriptions.isNotEmpty))
                  IconButton(
                    tooltip: '刷新订阅',
                    visualDensity: VisualDensity.compact,
                    onPressed: profile.isUpdating
                        ? null
                        : () => unawaited(
                            refreshProfileSubscription(context, ref, profile),
                          ),
                    icon: profile.isUpdating
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const AppIcon(Icons.refresh_rounded, size: 17),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (primaryGroup == null || visibleProxies.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: Text(
                    '暂无可用节点，点击上方配置名导入或切换订阅',
                    style: context.textTheme.bodySmall?.copyWith(
                      color: context.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              )
            else
              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  for (final proxy in visibleProxies)
                    _QuickNodeChip(
                      groupName: primaryGroup.name,
                      proxy: proxy,
                      testUrl: primaryGroup.testUrl,
                      selected: proxy.name == selectedName,
                      isDark: isDark,
                    ),
                  InkWell(
                    borderRadius: BorderRadius.circular(11),
                    onTap: () =>
                        globalState.appController.toPage(PageLabel.proxies),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(11),
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.05)
                            : Colors.black.withValues(alpha: 0.04),
                        border: Border.all(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.1)
                              : Colors.black.withValues(alpha: 0.08),
                        ),
                      ),
                      child: Text(
                        '全部节点 →',
                        style: context.textTheme.labelSmall?.copyWith(
                          color: context.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _QuickNodeChip extends ConsumerWidget {
  final String groupName;
  final Proxy proxy;
  final String? testUrl;
  final bool selected;
  final bool isDark;

  const _QuickNodeChip({
    required this.groupName,
    required this.proxy,
    required this.testUrl,
    required this.selected,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final delay = ref.watch(
      getDelayProvider(proxyName: proxy.name, testUrl: testUrl),
    );
    final delayText = delay != null && delay > 0 ? '${delay}ms' : '';
    final delayColor = delay == null || delay <= 0
        ? context.colorScheme.onSurfaceVariant
        : (delay < 150
              ? duiduiMintNeon
              : (delay < 350
                    ? const Color(0xFF67C2CF)
                    : const Color(0xFFFBBF24)));

    return InkWell(
      borderRadius: BorderRadius.circular(11),
      onTap: () {
        final ctrl = globalState.appController;
        ctrl.updateCurrentSelectedMap(groupName, proxy.name);
        unawaited(ctrl.changeProxy(groupName: groupName, proxyName: proxy.name));
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(11),
          color: selected
              ? (isDark
                    ? duiduiSakuraPink.withValues(alpha: 0.22)
                    : duiduiSakuraPink.withValues(alpha: 0.14))
              : (isDark
                    ? const Color(0x880A0F1E)
                    : const Color(0xFFF8FAFC)),
          border: Border.all(
            color: selected
                ? duiduiSakuraPink.withValues(alpha: 0.72)
                : (isDark
                      ? Colors.white.withValues(alpha: 0.09)
                      : Colors.black.withValues(alpha: 0.07)),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (selected) ...[
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: duiduiMintNeon,
                  boxShadow: isDark
                      ? [
                          BoxShadow(
                            color: duiduiMintNeon.withValues(alpha: 0.75),
                            blurRadius: 5,
                          ),
                        ]
                      : null,
                ),
              ),
              const SizedBox(width: 6),
            ],
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 148),
              child: EmojiText(
                proxy.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.textTheme.labelSmall?.copyWith(
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected && isDark ? Colors.white : null,
                ),
              ),
            ),
            if (delayText.isNotEmpty) ...[
              const SizedBox(width: 6),
              Text(
                delayText,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: delayColor,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

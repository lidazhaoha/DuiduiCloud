import 'package:bett_box/common/common.dart';
import 'package:bett_box/enum/enum.dart';
import 'package:bett_box/models/models.dart';
import 'package:bett_box/providers/app.dart';
import 'package:bett_box/state.dart';
import 'package:bett_box/pages/speed_test.dart';
import 'package:bett_box/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class NetworkSpeed extends ConsumerWidget {
  final DashboardTileSize? size;

  const NetworkSpeed({super.key, this.size});

  static const _initPoints = [Point(0, 0), Point(1, 0), Point(2, 0)];

  static List<Point> _getDownPoints(List<Traffic> traffics) {
    if (traffics.isEmpty) return _initPoints;
    final count = traffics.length;
    return List<Point>.generate(count + 2, (index) {
      if (index < 2) return Point(index.toDouble(), 0);
      return Point(index.toDouble(), traffics[index - 2].down.value.toDouble());
    }, growable: false);
  }

  static List<Point> _getUpPoints(List<Traffic> traffics) {
    if (traffics.isEmpty) return _initPoints;
    final count = traffics.length;
    return List<Point>.generate(count + 2, (index) {
      if (index < 2) return Point(index.toDouble(), 0);
      return Point(index.toDouble(), traffics[index - 2].up.value.toDouble());
    }, growable: false);
  }

  static Traffic _getLastTraffic(List<Traffic> traffics) {
    if (traffics.isEmpty) return Traffic();
    return traffics.last;
  }

  static TrafficValue _getPeakDown(List<Traffic> traffics) {
    var peak = 0;
    for (final item in traffics) {
      if (item.down.value > peak) peak = item.down.value;
    }
    return TrafficValue(value: peak);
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

  Widget _buildAuroraShell({
    required BuildContext context,
    required bool isDark,
    required double height,
    required Widget child,
  }) {
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.13)
        : duiduiSakuraPink.withValues(alpha: 0.22);
    return SizedBox(
      height: height,
      child: CommonCard(
        onPressed: () => BaseNavigator.push(context, const SpeedTestPage()),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 1:1 复刻暗夜粉青极光玻璃双色光晕底（浅色模式下自动转为轻奢粉青白卡）
            DecoratedBox(
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF101627) : Colors.white,
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(-0.88, -0.82),
                  radius: 1.25,
                  stops: const [0.0, 0.45, 1.0],
                  colors: isDark
                      ? [
                          duiduiBerryPink.withValues(alpha: 0.40),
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
            DecoratedBox(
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
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: borderColor, width: 1),
                ),
              ),
            ),
            child,
          ],
        ),
      ),
    );
  }

  Widget _buildUpCapsule(
    BuildContext context,
    TrafficValue up,
    TrafficValue peak, {
    required bool isDark,
    required bool showPeak,
  }) {
    final pillBg = isDark
        ? const Color(0xB8090D1A)
        : Colors.white.withValues(alpha: 0.84);
    final pillBorder = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : duiduiSakuraPink.withValues(alpha: 0.25);
    final textColor = isDark
        ? Colors.white.withValues(alpha: 0.92)
        : const Color(0xFF1E293B);
    final peakColor = isDark
        ? Colors.white.withValues(alpha: 0.46)
        : const Color(0xFF64748B);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: pillBg,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: pillBorder, width: 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _glowDot(duiduiSakuraPink, size: 6.5),
              const SizedBox(width: 6),
              Text(
                '上行 ${up.showValue} ${up.showUnit}/s',
                style: context.textTheme.labelSmall?.copyWith(
                  color: textColor,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
        if (showPeak) ...[
          const SizedBox(height: 5),
          Text(
            '峰值 ${peak.showValue} ${peak.showUnit}/s',
            style: context.textTheme.labelSmall?.copyWith(
              fontSize: 11,
              color: peakColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildHeroBody(
    BuildContext context,
    WidgetRef ref, {
    required bool isDark,
    required bool compact,
  }) {
    final downAccent = isDark ? duiduiMintGlow : const Color(0xFF0D9488);
    final lineDownColor = isDark ? duiduiMintNeon : const Color(0xFF14B8A6);
    final labelColor = isDark
        ? Colors.white.withValues(alpha: 0.68)
        : const Color(0xFF475569);
    final unitColor = isDark
        ? Colors.white.withValues(alpha: 0.72)
        : const Color(0xFF64748B);

    return RepaintBoundary(
      child: ValueListenableBuilder<int>(
        valueListenable: dashboardRefreshManager.tick1s,
        builder: (_, _, _) {
          final traffics = ref.read(trafficsProvider).list;
          final downPoints = _getDownPoints(traffics);
          final upPoints = _getUpPoints(traffics);
          final traffic = _getLastTraffic(traffics);
          final peak = _getPeakDown(traffics);

          final downBlock = Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _glowDot(lineDownColor, size: 7),
                  const SizedBox(width: 6),
                  Text(
                    '实时下行',
                    style: context.textTheme.labelMedium?.copyWith(
                      color: labelColor,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              SizedBox(height: compact ? 4 : 6),
              Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    traffic.down.showValue,
                    style: TextStyle(
                      fontSize: compact ? 26 : 34,
                      fontWeight: FontWeight.w800,
                      height: 1.0,
                      letterSpacing: -0.6,
                      color: downAccent,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      shadows: isDark
                          ? [
                              Shadow(
                                color: duiduiMintNeon.withValues(alpha: 0.45),
                                blurRadius: 14,
                              ),
                            ]
                          : null,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '${traffic.down.showUnit}/s',
                    style: context.textTheme.bodyMedium?.copyWith(
                      color: unitColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          );

          final chart = AuroraDualLineChart(
            downPoints: downPoints,
            upPoints: upPoints,
            downColor: lineDownColor,
            upColor: duiduiSakuraPink,
            isDark: isDark,
          );

          if (compact) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: downBlock,
                        ),
                      ),
                      const SizedBox(width: 8),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.topEnd,
                        child: _buildUpCapsule(
                          context,
                          traffic.up,
                          peak,
                          isDark: isDark,
                          showPeak: false,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Expanded(child: chart),
                ],
              ),
            );
          }

          return Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: downBlock,
                      ),
                    ),
                    const SizedBox(width: 10),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.topEnd,
                      child: _buildUpCapsule(
                        context,
                        traffic.up,
                        peak,
                        isDark: isDark,
                        showPeak: true,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Expanded(child: chart),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = context.colorScheme.brightness == Brightness.dark;
    final tileSize = size;
    if (tileSize != null) {
      return _buildAuroraShell(
        context: context,
        isDark: isDark,
        height: getWidgetHeight(context, tileSize.rows),
        child: _buildHeroBody(
          context,
          ref,
          isDark: isDark,
          compact: tileSize.rows <= 1,
        ),
      );
    }
    return _buildAuroraShell(
      context: context,
      isDark: isDark,
      height: getWidgetHeight(context, 2),
      child: _buildHeroBody(context, ref, isDark: isDark, compact: false),
    );
  }
}

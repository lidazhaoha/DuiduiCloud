import 'package:bett_box/common/common.dart';
import 'package:bett_box/pages/pages.dart';
import 'package:bett_box/providers/providers.dart';
import 'package:bett_box/state.dart';
import 'package:bett_box/widgets/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const _unitHeight = 96.0;
const _spacing = 10.0;

enum _TileSize {
  small(1, 1),
  wide(2, 1),
  tall(1, 2);

  final int cross;
  final int main;

  const _TileSize(this.cross, this.main);

  _TileSize get next => values[(index + 1) % values.length];
}

class _Tile {
  final _ToolItem item;
  final _TileSize size;

  const _Tile(this.item, this.size);

  String get value => '${item.id}:${size.name}';
}

List<_Tile> _resolveTiles(List<_ToolItem> tools, List<String> saved) {
  final byId = {for (final tool in tools) tool.id: tool};
  final seen = <String>{};
  final tiles = <_Tile>[];
  for (final entry in saved) {
    final parts = entry.split(':');
    final tool = byId[parts.first];
    if (tool == null || !seen.add(tool.id)) continue;
    final size = _TileSize.values.firstWhere(
      (size) => size.name == parts.elementAtOrNull(1),
      orElse: () => tool.size,
    );
    tiles.add(_Tile(tool, size));
  }
  for (final tool in tools) {
    if (seen.add(tool.id)) tiles.add(_Tile(tool, tool.size));
  }
  return tiles;
}

typedef ToolboxEntry = ({
  IconData icon,
  Color color,
  String title,
  void Function(BuildContext context) open,
});

List<ToolboxEntry> orderedToolboxEntries(List<String> saved) => [
  for (final tile in _resolveTiles(_buildTools(), saved))
    (
      icon: tile.item.icon,
      color: tile.item.color,
      title: tile.item.title,
      open: tile.item.open,
    ),
];

class _ToolItem {
  final String id;
  final IconData icon;
  final Color color;
  final String title;
  final String description;
  final _TileSize size;
  final void Function(BuildContext context) open;

  const _ToolItem({
    required this.id,
    required this.icon,
    required this.color,
    required this.title,
    required this.description,
    required this.open,
    this.size = _TileSize.small,
  });
}

List<_ToolItem> _buildTools() {
  void push(BuildContext context, Widget page) =>
      BaseNavigator.push(context, page);
  return [
    _ToolItem(
      id: 'speedTest',
      icon: Icons.speed_rounded,
      color: duiduiMintNeon,
      title: appLocalizations.speedTest,
      description: appLocalizations.toolSpeedTestDesc,
      size: _TileSize.wide,
      open: (context) => push(context, const SpeedTestPage()),
    ),
    _ToolItem(
      id: 'routeTrace',
      icon: Icons.route_rounded,
      color: duiduiSakuraPink,
      title: appLocalizations.routeTrace,
      description: appLocalizations.routeTraceDesc,
      size: _TileSize.tall,
      open: (context) => push(context, const RouteTracePage()),
    ),
    _ToolItem(
      id: 'ipLookup',
      icon: Icons.travel_explore_rounded,
      color: duiduiMintGlow,
      title: appLocalizations.ipLookup,
      description: appLocalizations.ipLookupDesc,
      open: (context) => push(context, const IpLookupPage()),
    ),
    _ToolItem(
      id: 'mrsLookup',
      icon: Icons.manage_search_rounded,
      color: const Color(0xFFFBBF24),
      title: appLocalizations.mrsLookup,
      description: appLocalizations.mrsLookupDesc,
      open: (context) => push(context, const MrsLookupPage()),
    ),
    _ToolItem(
      id: 'dnsQuery',
      icon: Icons.dns_rounded,
      color: const Color(0xFF38BDF8),
      title: appLocalizations.dnsQuery,
      description: appLocalizations.dnsQueryDesc,
      open: (context) => push(context, const DnsQueryPage()),
    ),
    _ToolItem(
      id: 'natTest',
      icon: Icons.hub_rounded,
      color: duiduiBerryPink,
      title: appLocalizations.natTest,
      description: appLocalizations.natTestDesc,
      open: (context) => push(context, const NatTestPage()),
    ),
    _ToolItem(
      id: 'localPing',
      icon: Icons.network_ping_rounded,
      color: const Color(0xFF2DD4BF),
      title: appLocalizations.localPing,
      description: appLocalizations.localPingDesc,
      open: (context) => push(context, const LocalPingPage()),
    ),
    _ToolItem(
      id: 'traceroute',
      icon: Icons.alt_route_rounded,
      color: const Color(0xFFA78BFA),
      title: appLocalizations.traceroute,
      description: appLocalizations.tracerouteDesc,
      open: (context) => push(context, const TraceroutePage()),
    ),
    _ToolItem(
      id: 'iperf',
      icon: Icons.lan_rounded,
      color: const Color(0xFFFB7185),
      title: appLocalizations.iperfTest,
      description: appLocalizations.iperfTestDesc,
      open: (context) => push(context, const IperfPage()),
    ),
    _ToolItem(
      id: 'ageTool',
      icon: Icons.lock_rounded,
      color: const Color(0xFFC084FC),
      title: appLocalizations.ageTool,
      description: appLocalizations.ageToolDesc,
      open: (context) => push(context, const AgeToolPage()),
    ),
    _ToolItem(
      id: 'connectivity',
      icon: Icons.wifi_tethering_rounded,
      color: duiduiMintNeon,
      title: appLocalizations.mediaUnlock,
      description: appLocalizations.toolConnectivityDesc,
      open: (context) => showExtend(
        context,
        builder: (_, type) => MediaUnlockPage(type: type),
      ),
    ),
    _ToolItem(
      id: 'trafficStats',
      icon: Icons.data_usage_rounded,
      color: duiduiSakuraPink,
      title: appLocalizations.trafficUsage,
      description: appLocalizations.trafficStatsDesc,
      open: (context) => push(context, const TrafficStatsPage()),
    ),
  ];
}

class ToolboxView extends ConsumerStatefulWidget {
  const ToolboxView({super.key});

  @override
  ConsumerState<ToolboxView> createState() => _ToolboxViewState();
}

class _ToolboxViewState extends ConsumerState<ToolboxView> {
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    ToolHistoryStore.instance.preload();
  }

  List<_Tile> _tiles() => _resolveTiles(
    _buildTools(),
    ref.read(appSettingProvider.select((state) => state.toolboxTiles)),
  );

  void _save(List<_Tile> tiles) {
    ref
        .read(appSettingProvider.notifier)
        .updateState(
          (state) => state.copyWith(
            toolboxTiles: [for (final tile in tiles) tile.value],
          ),
        );
  }

  void _setEditing(bool value) {
    if (_editing == value) return;
    setState(() => _editing = value);
  }

  void _resize(_Tile target) {
    _save([
      for (final tile in _tiles())
        tile.item.id == target.item.id
            ? _Tile(tile.item, tile.size.next)
            : tile,
    ]);
  }

  void _move(_Tile from, _Tile to) {
    final tiles = _tiles();
    final source = tiles.indexWhere((tile) => tile.item.id == from.item.id);
    final target = tiles.indexWhere((tile) => tile.item.id == to.item.id);
    if (source < 0 || target < 0 || source == target) return;
    tiles.insert(target, tiles.removeAt(source));
    _save(tiles);
  }

  void _reset() {
    ref
        .read(appSettingProvider.notifier)
        .updateState((state) => state.copyWith(toolboxTiles: const []));
  }

  @override
  Widget build(BuildContext context) {
    final columns = ref.watch(getProxiesColumnsProvider);
    final isMobileView = ref.watch(isMobileViewProvider);
    final saved = ref.watch(
      appSettingProvider.select((state) => state.toolboxTiles),
    );
    final tiles = _resolveTiles(_buildTools(), saved);
    final body = SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const DuiduiAuroraDivider(),
          AnimatedSize(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _editing
                ? Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: ToolNote(
                      icon: Icons.touch_app_outlined,
                      text: globalState.isAndroidTV
                          ? appLocalizations.toolboxEditTipTv
                          : system.isDesktop
                          ? appLocalizations.toolboxEditTipDesktop
                          : appLocalizations.toolboxEditTip,
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
          EditableGrid<_Tile>(
            items: tiles,
            editing: _editing,
            crossAxisCount: columns,
            crossAxisSpacing: _spacing,
            mainAxisSpacing: _spacing,
            mainAxisExtent: _unitHeight + _spacing,
            keyOf: (tile) => tile.item.id,
            crossAxisCellCountOf: (tile) => tile.size.cross,
            mainAxisCellCountOf: (tile) => tile.size.main,
            canResize: (_) => true,
            onResize: _resize,
            onMove: _move,
            itemBuilder: (context, tile) =>
                _ToolCard(tile: tile, onTap: () => tile.item.open(context)),
          ),
        ],
      ),
    );
    return CommonScaffold(
      title: appLocalizations.toolbox,
      titleWidget: DuiduiPageTitle(
        icon: Icons.handyman_rounded,
        title: appLocalizations.toolbox,
        badge: isMobileView ? null : '极光实验室',
        subtitle: isMobileView ? null : '${tiles.length} 项网络诊断与内核工具 · 点击右上角可自由排版',
        dotColor: duiduiMintNeon,
      ),
      actions: _editing
          ? [
              IconButton(
                tooltip: appLocalizations.reset,
                onPressed: _reset,
                icon: const AppIcon(Icons.restart_alt_rounded),
              ),
              IconButton(
                tooltip: appLocalizations.save,
                onPressed: () => _setEditing(false),
                icon: const AppIcon(Icons.check_rounded),
              ),
            ]
          : [
              IconButton(
                tooltip: appLocalizations.edit,
                onPressed: () => _setEditing(true),
                icon: const AppIcon(Icons.dashboard_customize_outlined),
              ),
            ],
      body: _editing
          ? SystemBackBlock(
              child: CommonPopScope(
                onPop: () {
                  _setEditing(false);
                  return false;
                },
                child: body,
              ),
            )
          : body,
    );
  }
}

class _ToolCard extends StatefulWidget {
  final _Tile tile;
  final VoidCallback onTap;

  const _ToolCard({required this.tile, required this.onTap});

  @override
  State<_ToolCard> createState() => _ToolCardState();
}

class _ToolCardState extends State<_ToolCard> {
  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final item = widget.tile.item;
    final size = widget.tile.size;
    final active = _hovered || _pressed || _focused;
    final accent = isDark
        ? item.color
        : Color.lerp(item.color, Colors.black, 0.18)!;
    final secondaryAurora = accent == duiduiSakuraPink || accent == duiduiBerryPink
        ? duiduiMintNeon
        : duiduiSakuraPink;

    Widget iconBox(double dimension, double iconSize) => DuiduiIconBadge(
      icon: item.icon,
      color: item.color,
      size: dimension,
      iconSize: iconSize,
      active: active,
    );

    Widget watermark(double iconSize) => TweenAnimationBuilder<Color?>(
      duration: const Duration(milliseconds: 220),
      tween: ColorTween(
        end: accent.withValues(
          alpha: active ? (isDark ? 0.22 : 0.14) : (isDark ? 0.09 : 0.06),
        ),
      ),
      builder: (_, color, _) =>
          Icon(context.resolveIcon(item.icon), size: iconSize, color: color),
    );

    Widget auroraWash({required bool hero}) => Positioned.fill(
      child: IgnorePointer(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          decoration: BoxDecoration(
            gradient: hero
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      accent.withValues(
                        alpha: active
                            ? (isDark ? 0.18 : 0.11)
                            : (isDark ? 0.11 : 0.06),
                      ),
                      Colors.transparent,
                      secondaryAurora.withValues(
                        alpha: active
                            ? (isDark ? 0.14 : 0.08)
                            : (isDark ? 0.07 : 0.04),
                      ),
                    ],
                  )
                : RadialGradient(
                    center: const Alignment(-0.85, -0.85),
                    radius: 1.35,
                    colors: [
                      accent.withValues(
                        alpha: active
                            ? (isDark ? 0.18 : 0.10)
                            : (isDark ? 0.09 : 0.05),
                      ),
                      Colors.transparent,
                    ],
                  ),
          ),
        ),
      ),
    );

    final title = context.textTheme.bodyMedium?.copyWith(
      fontWeight: FontWeight.w700,
      color: isDark ? Colors.white.withValues(alpha: 0.95) : colorScheme.onSurface,
    );
    final description = context.textTheme.labelSmall?.copyWith(
      color: isDark
          ? Colors.white.withValues(alpha: 0.62)
          : colorScheme.onSurfaceVariant,
      height: 1.32,
    );
    final content = switch (size) {
      _TileSize.small => Stack(
        children: [
          auroraWash(hero: false),
          Padding(
            padding: const EdgeInsets.all(13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    iconBox(32, 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: title,
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                Text(
                  item.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: description,
                ),
              ],
            ),
          ),
        ],
      ),
      _TileSize.wide => Stack(
        children: [
          auroraWash(hero: true),
          PositionedDirectional(end: -14, bottom: -22, child: watermark(106)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                iconBox(46, 24),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: accent,
                              boxShadow: isDark
                                  ? [
                                      BoxShadow(
                                        color: accent.withValues(alpha: 0.7),
                                        blurRadius: 6,
                                      ),
                                    ]
                                  : null,
                            ),
                          ),
                          const SizedBox(width: 7),
                          Flexible(
                            child: Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.96)
                                    : colorScheme.onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        item.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.textTheme.bodySmall?.copyWith(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.65)
                              : colorScheme.onSurfaceVariant,
                          height: 1.32,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 24),
              ],
            ),
          ),
        ],
      ),
      _TileSize.tall => Stack(
        children: [
          auroraWash(hero: true),
          PositionedDirectional(end: -18, top: -18, child: watermark(98)),
          Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                iconBox(44, 23),
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.bottomStart,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: accent,
                                boxShadow: isDark
                                    ? [
                                        BoxShadow(
                                          color: accent.withValues(alpha: 0.7),
                                          blurRadius: 6,
                                        ),
                                      ]
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 7),
                            Flexible(
                              child: Text(
                                item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: isDark
                                      ? Colors.white.withValues(alpha: 0.96)
                                      : colorScheme.onSurface,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          item.description,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: context.textTheme.bodySmall?.copyWith(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.65)
                                : colorScheme.onSurfaceVariant,
                            height: 1.32,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: accent.withValues(
                        alpha: active
                            ? (isDark ? 0.24 : 0.16)
                            : (isDark ? 0.12 : 0.08),
                      ),
                      border: Border.all(
                        color: accent.withValues(
                          alpha: active
                              ? (isDark ? 0.62 : 0.45)
                              : (isDark ? 0.30 : 0.20),
                        ),
                      ),
                      boxShadow: isDark && active
                          ? [
                              BoxShadow(
                                color: accent.withValues(alpha: 0.35),
                                blurRadius: 10,
                              ),
                            ]
                          : null,
                    ),
                    child: Icon(
                      context.resolveIcon(Icons.arrow_forward_rounded),
                      size: 15,
                      color: accent,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    };
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Listener(
        onPointerDown: (_) => setState(() => _pressed = true),
        onPointerUp: (_) => setState(() => _pressed = false),
        onPointerCancel: (_) => setState(() => _pressed = false),
        child: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onFocusChange: (focused) {
            if (focused != _focused) setState(() => _focused = focused);
          },
          child: CommonCard(
            radius: 22,
            onPressed: widget.onTap,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              switchInCurve: Curves.easeOutBack,
              switchOutCurve: Curves.easeIn,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: ScaleTransition(
                  scale: Tween(begin: 0.94, end: 1.0).animate(animation),
                  child: child,
                ),
              ),
              child: KeyedSubtree(
                key: ValueKey(size),
                child: SizedBox.expand(child: content),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

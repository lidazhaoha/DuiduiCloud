import 'dart:async';

import 'package:bett_box/common/common.dart';
import 'package:bett_box/models/models.dart';
import 'package:bett_box/pages/pages.dart';
import 'package:bett_box/providers/providers.dart';
import 'package:bett_box/state.dart';
import 'package:bett_box/widgets/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/svg.dart';
import 'package:material_ui/material_ui.dart';

import 'cockpit_bus.dart';

enum _UnlockTab {
  featured('精选', [
    MediaPlatform.openai,
    MediaPlatform.claude,
    MediaPlatform.gemini,
    MediaPlatform.grok,
    MediaPlatform.netflix,
    MediaPlatform.youtube,
    MediaPlatform.disney,
    MediaPlatform.tiktok,
    MediaPlatform.spotify,
    MediaPlatform.reddit,
    MediaPlatform.cloudflare,
    MediaPlatform.telegram,
  ]),
  ai('AI', [
    MediaPlatform.openai,
    MediaPlatform.claude,
    MediaPlatform.gemini,
    MediaPlatform.grok,
    MediaPlatform.perplexity,
    MediaPlatform.openrouter,
    MediaPlatform.opencode,
    MediaPlatform.suno,
    MediaPlatform.cloudflare,
  ]),
  streaming('流媒体', [
    MediaPlatform.netflix,
    MediaPlatform.disney,
    MediaPlatform.youtube,
    MediaPlatform.youtubemusic,
    MediaPlatform.spotify,
    MediaPlatform.tiktok,
    MediaPlatform.iqiyi,
    MediaPlatform.crunchyroll,
  ]),
  common('常用', [
    MediaPlatform.reddit,
    MediaPlatform.x,
    MediaPlatform.discord,
    MediaPlatform.telegram,
    MediaPlatform.github,
    MediaPlatform.apple,
    MediaPlatform.steam,
    MediaPlatform.paypal,
    MediaPlatform.v2ex,
    MediaPlatform.medium,
    MediaPlatform.wikipedia,
    MediaPlatform.npm,
  ]);

  final String label;
  final List<MediaPlatform> platforms;

  const _UnlockTab(this.label, this.platforms);
}

/// 怼怼云「带小图标解锁矩阵」首页大卡
class DuiduiUnlockCard extends ConsumerStatefulWidget {
  const DuiduiUnlockCard({super.key});

  @override
  ConsumerState<DuiduiUnlockCard> createState() => _DuiduiUnlockCardState();
}

class _DuiduiUnlockCardState extends ConsumerState<DuiduiUnlockCard> {
  static const _amberGlow = Color(0xFFFBBF24);
  static const _cherryRed = Color(0xFFFF4D6D);
  static const _cherryRedText = Color(0xFFFF6B81);
  static const _lightMintAccent = Color(0xFF0D9488);
  static const _lightRedText = Color(0xFFE11D48);
  static const _lightAmberText = Color(0xFFD97706);

  static const Map<MediaPlatform, String> _platformDomains = {
    MediaPlatform.openai: 'chatgpt.com',
    MediaPlatform.claude: 'claude.ai',
    MediaPlatform.gemini: 'gemini.google.com',
    MediaPlatform.grok: 'grok.com',
    MediaPlatform.perplexity: 'www.perplexity.ai',
    MediaPlatform.openrouter: 'openrouter.ai',
    MediaPlatform.opencode: 'opencode.ai',
    MediaPlatform.suno: 'suno.com',
    MediaPlatform.cloudflare: 'www.cloudflare.com',
    MediaPlatform.netflix: 'www.netflix.com',
    MediaPlatform.disney: 'www.disneyplus.com',
    MediaPlatform.youtube: 'www.youtube.com',
    MediaPlatform.youtubemusic: 'music.youtube.com',
    MediaPlatform.spotify: 'open.spotify.com',
    MediaPlatform.tiktok: 'www.tiktok.com',
    MediaPlatform.iqiyi: 'www.iq.com',
    MediaPlatform.crunchyroll: 'www.crunchyroll.com',
    MediaPlatform.reddit: 'www.reddit.com',
    MediaPlatform.x: 'x.com',
    MediaPlatform.discord: 'discord.com',
    MediaPlatform.telegram: 't.me',
    MediaPlatform.github: 'github.com',
    MediaPlatform.apple: 'www.apple.com',
    MediaPlatform.steam: 'store.steampowered.com',
    MediaPlatform.paypal: 'www.paypal.com',
    MediaPlatform.v2ex: 'www.v2ex.com',
    MediaPlatform.medium: 'medium.com',
    MediaPlatform.wikipedia: 'en.wikipedia.org',
    MediaPlatform.npm: 'registry.npmjs.org',
  };

  static int? _lastCheckedIpNum;
  static String? _lastCheckedNode;

  _UnlockTab _activeTab = _UnlockTab.featured;
  Timer? _initTimer;
  Timer? _nodeChangeTimer;

  List<MediaPlatform> get _activePlatforms => _activeTab.platforms;

  void _runPlatformsCheck(List<MediaPlatform> platforms, {bool force = false}) {
    _lastCheckedIpNum = ref.read(checkIpNumProvider);
    _lastCheckedNode = globalState.getCurrentOutboundNode();
    mediaUnlockState.checkPlatforms(platforms, force: force);
  }

  @override
  void initState() {
    super.initState();
    final isRunning = ref.read(runTimeProvider) != null;
    final currentResults = mediaUnlockState.state.value.results;
    final hasAnyResult = _activePlatforms.any(currentResults.containsKey);
    final currentIpNum = ref.read(checkIpNumProvider);
    final currentNode = globalState.getCurrentOutboundNode();
    final refreshOnChange =
        ref.read(appSettingProvider).mediaUnlockRefreshOnNodeChange;
    final staleAcrossPages =
        refreshOnChange &&
        _lastCheckedIpNum != null &&
        (_lastCheckedIpNum != currentIpNum || _lastCheckedNode != currentNode);

    if (isRunning && (!hasAnyResult || staleAcrossPages)) {
      _initTimer = Timer(const Duration(milliseconds: 350), () {
        if (!mounted) return;
        if (ref.read(runTimeProvider) == null) return;
        final latest = mediaUnlockState.state.value;
        final stillEmpty = !_activePlatforms.any(latest.results.containsKey);
        if (stillEmpty || staleAcrossPages) {
          _runPlatformsCheck(_activePlatforms, force: staleAcrossPages);
        }
      });
    }
  }

  @override
  void dispose() {
    _initTimer?.cancel();
    _nodeChangeTimer?.cancel();
    super.dispose();
  }

  void _scheduleNodeChangeRefresh() {
    if (!ref.read(appSettingProvider).mediaUnlockRefreshOnNodeChange) return;
    if (ref.read(runTimeProvider) == null) return;
    _nodeChangeTimer?.cancel();
    _nodeChangeTimer = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      if (ref.read(runTimeProvider) == null) return;
      if (!ref.read(appSettingProvider).mediaUnlockRefreshOnNodeChange) return;
      _runPlatformsCheck(_activePlatforms, force: true);
    });
  }

  void _tracePlatformRule(MediaPlatform platform) {
    final domain = _platformDomains[platform] ?? '${platform.name}.com';
    CockpitBus.requestTrace(domain, ruleMode: true);
    globalState.showNotifier('已发送 $domain 至下方追踪分流规则');
  }

  void _openFullPage() {
    unawaited(
      showExtend<void>(
        context,
        builder: (_, type) => MediaUnlockPage(type: type),
      ),
    );
  }

  String _formatTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  String _normalizeRegionText(String? rawRegion) {
    if (rawRegion == null || rawRegion.trim().isEmpty) return '';
    return utils.normalizeRegion(rawRegion);
  }

  String _regionWithFlag(String normalizedRegion) {
    if (normalizedRegion.isEmpty) return '';
    if (normalizedRegion.length == 2) {
      return '${utils.countryCodeToEmoji(normalizedRegion)} $normalizedRegion';
    }
    return normalizedRegion;
  }

  Widget _buildSummaryBadge({
    required int unlockedCount,
    required int checkedCount,
    required int totalCount,
    required bool isDark,
  }) {
    if (checkedCount == 0) return const SizedBox.shrink();
    final hasUnlocked = unlockedCount > 0;
    final badgeColor = hasUnlocked
        ? (isDark ? duiduiMintNeon : mediaUnlockGreen)
        : (isDark ? _cherryRed : _lightRedText);
    final textColor = hasUnlocked
        ? (isDark ? duiduiMintGlow : const Color(0xFF047857))
        : (isDark ? _cherryRedText : _lightRedText);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
      decoration: BoxDecoration(
        color: badgeColor.withValues(alpha: isDark ? 0.16 : 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: badgeColor.withValues(alpha: isDark ? 0.42 : 0.30),
        ),
      ),
      child: Text(
        '$unlockedCount/$totalCount 已通',
        maxLines: 1,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: textColor,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }

  Widget _buildTabStrip(BuildContext context, {required bool isDark}) {
    return Container(
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0x88090E1C)
            : Colors.black.withValues(alpha: 0.045),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.07)
              : Colors.black.withValues(alpha: 0.05),
        ),
      ),
      child: Wrap(
        spacing: 2,
        runSpacing: 2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final tab in _UnlockTab.values)
            _buildTabPill(context, tab: tab, isDark: isDark),
        ],
      ),
    );
  }

  Widget _buildTabPill(
    BuildContext context, {
    required _UnlockTab tab,
    required bool isDark,
  }) {
    final active = _activeTab == tab;
    final activeAccent = isDark ? duiduiMintNeon : _lightMintAccent;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: () {
          if (_activeTab == tab) return;
          setState(() => _activeTab = tab);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            color: active
                ? activeAccent.withValues(alpha: isDark ? 0.18 : 0.13)
                : Colors.transparent,
            border: Border.all(
              color: active
                  ? activeAccent.withValues(alpha: isDark ? 0.58 : 0.42)
                  : Colors.transparent,
            ),
            boxShadow: active && isDark
                ? [
                    BoxShadow(
                      color: duiduiMintNeon.withValues(alpha: 0.22),
                      blurRadius: 8,
                    ),
                  ]
                : null,
          ),
          child: Text(
            tab.label,
            style: context.textTheme.labelSmall?.copyWith(
              fontSize: 11.5,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              color: active
                  ? (isDark ? duiduiMintGlow : _lightMintAccent)
                  : context.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActionButtons({
    required bool isChecking,
    required bool isDark,
    required List<MediaPlatform> platforms,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            gradient: const LinearGradient(
              colors: [Color(0xFFFF709E), duiduiBerryPink],
            ),
            boxShadow: isDark
                ? [
                    BoxShadow(
                      color: duiduiBerryPink.withValues(alpha: 0.34),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: isChecking
                  ? null
                  : () => _runPlatformsCheck(platforms, force: true),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 5.5,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isChecking)
                      const SizedBox(
                        width: 11,
                        height: 11,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.9,
                          color: Colors.white,
                        ),
                      )
                    else
                      const Icon(
                        Icons.refresh_rounded,
                        size: 13.5,
                        color: Colors.white,
                      ),
                    const SizedBox(width: 5),
                    Text(
                      isChecking ? '检测中' : '一键检测',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 4),
        IconButton(
          tooltip: '全部 53 项',
          visualDensity: VisualDensity.compact,
          onPressed: _openFullPage,
          icon: const AppIcon(Icons.open_in_full_rounded, size: 17),
        ),
      ],
    );
  }

  Widget _buildHeader(
    BuildContext context, {
    required double maxWidth,
    required bool isDark,
    required bool isChecking,
    required List<MediaPlatform> platforms,
    required int unlockedCount,
    required int checkedCount,
  }) {
    final wideHeader = maxWidth >= 760;
    final showInlineBadge = maxWidth >= 420;

    final titleGroup = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [duiduiMintNeon, duiduiSakuraPink, duiduiBerryPink],
            ),
          ),
          child: const Icon(
            Icons.travel_explore_rounded,
            size: 16,
            color: Colors.white,
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            'AI & 流媒体解锁',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (showInlineBadge && checkedCount > 0) ...[
          const SizedBox(width: 8),
          _buildSummaryBadge(
            unlockedCount: unlockedCount,
            checkedCount: checkedCount,
            totalCount: platforms.length,
            isDark: isDark,
          ),
        ],
      ],
    );

    final actions = _buildActionButtons(
      isChecking: isChecking,
      isDark: isDark,
      platforms: platforms,
    );

    if (wideHeader) {
      return Row(
        children: [
          Expanded(child: titleGroup),
          const SizedBox(width: 12),
          _buildTabStrip(context, isDark: isDark),
          const SizedBox(width: 12),
          actions,
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(child: titleGroup),
            const SizedBox(width: 8),
            actions,
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _buildTabStrip(context, isDark: isDark),
            if (!showInlineBadge && checkedCount > 0)
              _buildSummaryBadge(
                unlockedCount: unlockedCount,
                checkedCount: checkedCount,
                totalCount: platforms.length,
                isDark: isDark,
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildPlatformIcon(
    MediaPlatform platform, {
    required MediaUnlockStatus status,
    required bool isDark,
  }) {
    final size = platform.iconSize;
    final double opacity = switch (status) {
      MediaUnlockStatus.blocked || MediaUnlockStatus.failed => 0.52,
      MediaUnlockStatus.unknown => 0.88,
      _ => 1.0,
    };

    final ColorFilter? colorFilter = platform.isMonochrome
        ? ColorFilter.mode(
            isDark
                ? Colors.white.withValues(alpha: 0.92)
                : const Color(0xFF1E293B),
            BlendMode.srcIn,
          )
        : null;

    Widget svgIcon = SvgPicture.asset(
      'assets/svg/${platform.icon}',
      width: size.width,
      height: size.height,
      fit: BoxFit.contain,
      colorFilter: colorFilter,
    );

    if (opacity < 1.0) {
      svgIcon = Opacity(opacity: opacity, child: svgIcon);
    }

    final darkBaseAlpha = platform == MediaPlatform.tiktok ? 0.16 : 0.07;

    return Container(
      width: 30,
      height: 30,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: darkBaseAlpha)
            : Colors.black.withValues(alpha: 0.045),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.06)
              : Colors.black.withValues(alpha: 0.04),
        ),
      ),
      child: svgIcon,
    );
  }

  Widget _buildStatusIndicator({
    required MediaUnlockStatus status,
    required bool isDark,
  }) {
    if (status == MediaUnlockStatus.testing) {
      return SizedBox(
        width: 11,
        height: 11,
        child: CircularProgressIndicator(
          strokeWidth: 1.8,
          color: isDark ? duiduiMintNeon : _lightMintAccent,
        ),
      );
    }

    final Color dotColor;
    final bool glowing;
    switch (status) {
      case MediaUnlockStatus.unlocked:
        dotColor = isDark ? duiduiMintNeon : mediaUnlockGreen;
        glowing = true;
      case MediaUnlockStatus.limited || MediaUnlockStatus.flagged:
        dotColor = isDark ? _amberGlow : mediaUnlockOrange;
        glowing = true;
      case MediaUnlockStatus.blocked || MediaUnlockStatus.failed:
        dotColor = _cherryRed;
        glowing = true;
      case MediaUnlockStatus.unknown || MediaUnlockStatus.testing:
        dotColor = isDark
            ? Colors.white.withValues(alpha: 0.24)
            : const Color(0xFFCBD5E1);
        glowing = false;
    }

    return Container(
      width: 7,
      height: 7,
      decoration: BoxDecoration(
        color: dotColor,
        shape: BoxShape.circle,
        boxShadow: glowing
            ? [
                BoxShadow(
                  color: dotColor.withValues(alpha: isDark ? 0.65 : 0.42),
                  blurRadius: 7,
                  spreadRadius: 0.8,
                ),
              ]
            : null,
      ),
    );
  }

  Color _tileBorderColor(MediaUnlockStatus status, bool isDark) {
    return switch (status) {
      MediaUnlockStatus.testing => (isDark ? duiduiMintNeon : _lightMintAccent)
          .withValues(alpha: isDark ? 0.46 : 0.36),
      MediaUnlockStatus.unlocked => (isDark ? duiduiMintNeon : mediaUnlockGreen)
          .withValues(alpha: isDark ? 0.28 : 0.26),
      MediaUnlockStatus.limited || MediaUnlockStatus.flagged =>
        (isDark ? _amberGlow : mediaUnlockOrange).withValues(
          alpha: isDark ? 0.30 : 0.28,
        ),
      MediaUnlockStatus.blocked || MediaUnlockStatus.failed =>
        (isDark ? _cherryRed : _lightRedText).withValues(
          alpha: isDark ? 0.28 : 0.22,
        ),
      MediaUnlockStatus.unknown =>
        isDark
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.black.withValues(alpha: 0.06),
    };
  }

  ({String text, Color color, bool useEmoji}) _resolveSubtitle(
    BuildContext context, {
    required MediaPlatform platform,
    required MediaUnlockStatus status,
    required MediaUnlockResult? result,
    required bool isDark,
  }) {
    switch (status) {
      case MediaUnlockStatus.testing:
        return (
          text: '检测中…',
          color: isDark ? duiduiMintGlow : _lightMintAccent,
          useEmoji: false,
        );
      case MediaUnlockStatus.unlocked ||
          MediaUnlockStatus.limited ||
          MediaUnlockStatus.flagged:
        final normRegion = _normalizeRegionText(result?.region);
        final colo = result?.colo?.trim() ?? '';
        final parts = <String>[];
        if (normRegion.isNotEmpty) {
          parts.add(_regionWithFlag(normRegion));
        } else if (colo.isNotEmpty) {
          parts.add(colo);
        } else {
          parts.add(mediaStatusText(status, platform));
        }
        if (result?.isWarp == true) {
          parts.add('WARP');
        }
        if (result?.latency case final ms? when ms > 0) {
          parts.add('${ms}ms');
        }
        final color = status == MediaUnlockStatus.unlocked
            ? (isDark ? duiduiMintGlow : const Color(0xFF059669))
            : (isDark ? _amberGlow : _lightAmberText);
        return (
          text: parts.join(' '),
          color: color,
          useEmoji: normRegion.length == 2,
        );
      case MediaUnlockStatus.blocked:
        return (
          text: '未解锁',
          color: isDark ? _cherryRedText : _lightRedText,
          useEmoji: false,
        );
      case MediaUnlockStatus.failed:
        return (
          text: '超时',
          color: isDark ? _cherryRedText : _lightRedText,
          useEmoji: false,
        );
      case MediaUnlockStatus.unknown:
        return (
          text: '点按检测',
          color: context.colorScheme.onSurfaceVariant.withValues(
            alpha: isDark ? 0.62 : 0.75,
          ),
          useEmoji: false,
        );
    }
  }

  String _buildTooltip(
    MediaPlatform platform,
    MediaUnlockStatus status,
    MediaUnlockResult? result,
  ) {
    final domain = _platformDomains[platform] ?? '${platform.name}.com';
    final info = <String>[platform.defaultName];
    if (status == MediaUnlockStatus.testing) {
      info.add('检测中…');
    } else if (status == MediaUnlockStatus.unknown) {
      info.add('未检测');
    } else {
      info.add(mediaStatusText(status, platform));
      final norm = _normalizeRegionText(result?.region);
      if (norm.isNotEmpty) info.add(norm);
      if (result?.colo case final colo? when colo.isNotEmpty) {
        info.add(colo);
      }
      if (result?.isWarp == true) info.add('WARP');
      if (result?.latency case final ms? when ms > 0) {
        info.add('${ms}ms');
      }
      if (result?.ip case final ip? when ip.isNotEmpty) {
        info.add(ip);
      }
    }
    return '${info.join(' · ')}\n单击单独重测 · 长按查 $domain 分流规则';
  }

  Widget _buildPlatformTile(
    BuildContext context, {
    required MediaPlatform platform,
    required MediaUnlockResult? result,
    required bool isTesting,
    required bool isDark,
  }) {
    final effectiveStatus = isTesting
        ? MediaUnlockStatus.testing
        : (result?.status ?? MediaUnlockStatus.unknown);
    final subtitle = _resolveSubtitle(
      context,
      platform: platform,
      status: effectiveStatus,
      result: result,
      isDark: isDark,
    );
    final subtitleStyle = TextStyle(
      fontSize: 10.5,
      fontWeight: FontWeight.w600,
      height: 1.2,
      color: subtitle.color,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return Tooltip(
      waitDuration: const Duration(milliseconds: 450),
      message: _buildTooltip(platform, effectiveStatus, result),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: isDark ? const Color(0x8C0A0F1E) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: _tileBorderColor(effectiveStatus, isDark),
            width: 1.0,
          ),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            hoverColor: isDark
                ? Colors.white.withValues(alpha: 0.05)
                : duiduiSakuraPink.withValues(alpha: 0.05),
            splashColor: duiduiMintNeon.withValues(alpha: 0.12),
            onTap: () => mediaUnlockState.checkSingle(platform),
            onLongPress: () => _tracePlatformRule(platform),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              child: Row(
                children: [
                  _buildPlatformIcon(
                    platform,
                    status: effectiveStatus,
                    isDark: isDark,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          platform.defaultName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            height: 1.25,
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.94)
                                : const Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 2),
                        if (subtitle.useEmoji)
                          EmojiText(
                            subtitle.text,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: subtitleStyle,
                          )
                        else
                          Text(
                            subtitle.text,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: subtitleStyle,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  _buildStatusIndicator(
                    status: effectiveStatus,
                    isDark: isDark,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMatrix(
    BuildContext context, {
    required double maxWidth,
    required List<MediaPlatform> platforms,
    required MediaUnlockState state,
    required bool isDark,
  }) {
    final columns = maxWidth >= 760
        ? 4
        : (maxWidth >= 500 ? 3 : 2);
    final rowCount = (platforms.length / columns).ceil();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (int row = 0; row < rowCount; row++) ...[
          if (row > 0) const SizedBox(height: 8),
          Row(
            children: [
              for (int col = 0; col < columns; col++) ...[
                if (col > 0) const SizedBox(width: 8),
                if (row * columns + col < platforms.length)
                  Expanded(
                    child: _buildPlatformTile(
                      context,
                      platform: platforms[row * columns + col],
                      result: state.results[platforms[row * columns + col]],
                      isTesting: state.testingPlatforms.contains(
                        platforms[row * columns + col],
                      ),
                      isDark: isDark,
                    ),
                  )
                else
                  const Expanded(child: SizedBox.shrink()),
              ],
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildFooterHint(
    BuildContext context, {
    required DateTime? lastChecked,
    required bool isDark,
  }) {
    final hintColor = context.colorScheme.onSurfaceVariant.withValues(
      alpha: isDark ? 0.56 : 0.70,
    );

    return Row(
      children: [
        Icon(Icons.touch_app_rounded, size: 12, color: hintColor),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            '点单个图标可单独重测 · 长按图标直查分流规则',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 10.5, color: hintColor),
          ),
        ),
        if (lastChecked != null) ...[
          const SizedBox(width: 8),
          Text(
            _formatTime(lastChecked),
            style: TextStyle(
              fontSize: 10.5,
              color: hintColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(checkIpNumProvider, (prev, next) {
      if (prev != null && prev != next) {
        _scheduleNodeChangeRefresh();
      }
    });

    final isDark = context.colorScheme.brightness == Brightness.dark;
    final platforms = _activePlatforms;

    return CommonCard(
      radius: 22,
      child: Stack(
        children: [
          if (isDark)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        duiduiMintNeon.withValues(alpha: 0.08),
                        const Color(0x0013192B),
                        duiduiBerryPink.withValues(alpha: 0.08),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
            child: ValueListenableBuilder<MediaUnlockState>(
              valueListenable: mediaUnlockState.state,
              builder: (context, state, _) {
                final isChecking =
                    platforms.any(state.testingPlatforms.contains) ||
                    mediaUnlockState.isBatchChecking(platforms);

                int unlockedCount = 0;
                int checkedCount = 0;
                for (final p in platforms) {
                  final res = state.results[p];
                  if (res == null) continue;
                  if (res.status != MediaUnlockStatus.unknown &&
                      res.status != MediaUnlockStatus.testing) {
                    checkedCount++;
                  }
                  if (res.status == MediaUnlockStatus.unlocked) {
                    unlockedCount++;
                  }
                }

                return LayoutBuilder(
                  builder: (context, constraints) {
                    final maxWidth = constraints.maxWidth;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildHeader(
                          context,
                          maxWidth: maxWidth,
                          isDark: isDark,
                          isChecking: isChecking,
                          platforms: platforms,
                          unlockedCount: unlockedCount,
                          checkedCount: checkedCount,
                        ),
                        const SizedBox(height: 12),
                        _buildMatrix(
                          context,
                          maxWidth: maxWidth,
                          platforms: platforms,
                          state: state,
                          isDark: isDark,
                        ),
                        const SizedBox(height: 10),
                        _buildFooterHint(
                          context,
                          lastChecked: state.lastChecked,
                          isDark: isDark,
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

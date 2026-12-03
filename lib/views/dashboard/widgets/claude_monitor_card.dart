import 'dart:async';
import 'dart:io';

import 'package:bett_box/common/common.dart';
import 'package:bett_box/providers/providers.dart';
import 'package:bett_box/state.dart';
import 'package:bett_box/widgets/widgets.dart';
import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import 'cockpit_bus.dart';

class _ClaudeCheckSnapshot {
  final String claudeIp;
  final String claudeLoc;
  final String claudeColo;
  final int? claudeLatencyMs;
  final int? anthropicLatencyMs;
  final String cfIp;
  final int? trustScore;
  final bool restricted;
  final String? restrictedReason;
  final String ipTypeLabel;
  final String asnText;
  final String locationText;
  final bool? isVpn;
  final bool? isProxy;
  final bool? isTor;
  final bool? isCrawler;
  final bool? isAbuser;
  final String? abuserScore;
  final String? verdictText;
  final DateTime checkedAt;
  final String? error;

  const _ClaudeCheckSnapshot({
    this.claudeIp = '',
    this.claudeLoc = '',
    this.claudeColo = '',
    this.claudeLatencyMs,
    this.anthropicLatencyMs,
    this.cfIp = '',
    this.trustScore,
    this.restricted = false,
    this.restrictedReason,
    this.ipTypeLabel = '',
    this.asnText = '',
    this.locationText = '',
    this.isVpn,
    this.isProxy,
    this.isTor,
    this.isCrawler,
    this.isAbuser,
    this.abuserScore,
    this.verdictText,
    required this.checkedAt,
    this.error,
  });
}

/// 1:1 参考 https://ip.net.coffee/claude/ 的 Claude AI 出口监测与 IP 纯净度大卡
class ClaudeMonitorCard extends ConsumerStatefulWidget {
  const ClaudeMonitorCard({super.key});

  @override
  ConsumerState<ClaudeMonitorCard> createState() => _ClaudeMonitorCardState();
}

class _ClaudeMonitorCardState extends ConsumerState<ClaudeMonitorCard> {
  static _ClaudeCheckSnapshot? _cached;
  static int? _lastCheckedIpNum;
  static String? _lastCheckedNode;
  static int _checkEpoch = 0;

  static const _restrictedRegions = <String, String>{
    'CN': '中国大陆',
    'HK': '中国香港',
    'MO': '中国澳门',
    'RU': '俄罗斯',
    'BY': '白俄罗斯',
    'IR': '伊朗',
    'KP': '朝鲜',
    'SY': '叙利亚',
    'CU': '古巴',
    'VN': '越南',
    'TR': '土耳其',
    'AF': '阿富汗',
    'MM': '缅甸',
    'VE': '委内瑞拉',
  };

  _ClaudeCheckSnapshot? _data = _cached;
  bool _loading = false;
  Timer? _refreshDebounce;
  bool _pendingRecheck = false;
  String? _inFlightNode;
  CancelToken? _activeCancelToken;
  Dio? _activeDio;

  @override
  void initState() {
    super.initState();
    final cached = _cached;
    if (cached != null && cached.claudeIp.isNotEmpty) {
      CockpitBus.setClaudeExitIp(cached.claudeIp);
    }
    final currentIpNum = ref.read(checkIpNumProvider);
    final currentNode = globalState.getCurrentOutboundNode();
    final stale =
        _lastCheckedIpNum != null &&
        (_lastCheckedIpNum != currentIpNum || _lastCheckedNode != currentNode);
    if (cached == null || cached.error != null || stale) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (ref.read(runTimeProvider) != null) {
          unawaited(_runCheck());
        }
      });
    }
  }

  @override
  void dispose() {
    _refreshDebounce?.cancel();
    _activeCancelToken?.cancel('disposed');
    _activeDio?.close(force: true);
    _activeCancelToken = null;
    _activeDio = null;
    super.dispose();
  }

  void _scheduleAutoCheck(Duration delay) {
    _refreshDebounce?.cancel();
    _refreshDebounce = Timer(delay, () {
      if (!mounted) return;
      if (ref.read(runTimeProvider) == null) return;
      final currentNode = globalState.getCurrentOutboundNode();
      if (_loading) {
        if (_inFlightNode != currentNode) {
          _pendingRecheck = true;
        }
        return;
      }
      unawaited(_runCheck());
    });
  }

  /// 当前内核的本地混合代理端口；内核未运行或未开放端口时返回 null。
  int? _activeProxyPort() {
    if (ref.read(runTimeProvider) == null) return null;
    final port = globalState.config.patchClashConfig.mixedPort;
    return port > 0 ? port : null;
  }

  /// 所有体检请求强制经由本地代理端口发出，绝不回退直连：
  /// 内核中途停止时请求会直接失败，而不会把用户真实 IP 暴露给探测与风控服务。
  Dio _createProxyDio(
    int proxyPort, {
    Duration timeout = const Duration(seconds: 9),
  }) {
    final dio = Dio(
      BaseOptions(
        connectTimeout: timeout,
        receiveTimeout: timeout,
        sendTimeout: timeout,
        headers: {'User-Agent': browserUa},
      ),
    );
    dio.httpClientAdapter = IOHttpClientAdapter(
      createHttpClient: () {
        final client = HttpClient();
        client.connectionTimeout = timeout;
        client.findProxy = (_) => 'PROXY localhost:$proxyPort';
        return client;
      },
    );
    return dio;
  }

  Map<String, String> _parseTrace(String body) {
    final map = <String, String>{};
    for (final line in body.split('\n')) {
      final idx = line.indexOf('=');
      if (idx <= 0) continue;
      final k = line.substring(0, idx).trim();
      final v = line.substring(idx + 1).trim();
      if (k.isNotEmpty) map[k] = v;
    }
    return map;
  }

  Future<({Map<String, String> trace, int? latencyMs})> _fetchTrace(
    Dio dio,
    String url,
    CancelToken cancelToken,
  ) async {
    final sw = Stopwatch()..start();
    try {
      final res = await dio.get<String>(
        url,
        cancelToken: cancelToken,
        options: Options(responseType: ResponseType.plain),
      );
      sw.stop();
      if (res.statusCode == 200 && res.data != null && res.data!.contains('ip=')) {
        return (trace: _parseTrace(res.data!), latencyMs: sw.elapsedMilliseconds);
      }
    } catch (_) {}
    return (trace: const <String, String>{}, latencyMs: null);
  }

  bool? _asBool(dynamic v) {
    if (v is bool) return v;
    return null;
  }

  String _formatIpType(Map<String, dynamic> d) {
    final isRes = d['isResidential'] == true;
    final isMob = d['is_mobile'] == true;
    final isDc = d['is_datacenter'] == true;
    final cType = (d['company_type'] ?? d['asn_kind'] ?? '').toString().toLowerCase();
    if (isMob) return '移动家宽';
    if (isRes || cType == 'isp') return '原生住宅';
    if (cType == 'business') return '商业宽带';
    if (cType == 'education') return '教育网';
    if (isDc || cType == 'hosting') return '机房 IDC';
    return '常规网络';
  }

  String _scoreLabel(int score) {
    if (score >= 95) return '极度纯净';
    if (score >= 80) return '纯净可信';
    if (score >= 50) return '良好可用';
    if (score >= 25) return '中性偏险';
    return '高危风控';
  }

  String _scoreComment(int score) {
    if (score >= 95) return '该 IP 信誉极佳，适合长期稳定使用 Claude';
    if (score >= 80) return '该 IP 信誉优异，触发风控概率较低';
    if (score >= 50) return '该 IP 存在轻微风险，偶发人机验证';
    if (score >= 25) return '该 IP 存在一定风险，建议切换更纯净节点';
    return '该 IP 风险极高，易触发封控，强烈建议更换节点';
  }

  Future<void> _runCheck() async {
    if (_loading) return;
    final proxyPort = _activeProxyPort();
    if (proxyPort == null) return;
    final epoch = ++_checkEpoch;
    final checkedIpNum = ref.read(checkIpNumProvider);
    final checkedNode = globalState.getCurrentOutboundNode();
    _inFlightNode = checkedNode;
    final cancelToken = CancelToken();
    final dio = _createProxyDio(proxyPort);
    _activeCancelToken = cancelToken;
    _activeDio = dio;
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        _fetchTrace(dio, 'https://claude.ai/cdn-cgi/trace', cancelToken),
        _fetchTrace(
          dio,
          'https://www.anthropic.com/cdn-cgi/trace',
          cancelToken,
        ),
        _fetchTrace(dio, 'https://1.1.1.1/cdn-cgi/trace', cancelToken),
      ]);
      if (!mounted || epoch != _checkEpoch || cancelToken.isCancelled) return;

      final claudeRes = results[0];
      final anthropicRes = results[1];
      final cfRes = results[2];

      final claudeIp = claudeRes.trace['ip'] ?? anthropicRes.trace['ip'] ?? '';
      final claudeLoc = (claudeRes.trace['loc'] ?? anthropicRes.trace['loc'] ?? '')
          .toUpperCase();
      final claudeColo = claudeRes.trace['colo'] ?? anthropicRes.trace['colo'] ?? '';
      final cfIp = cfRes.trace['ip'] ?? '';

      if (claudeIp.isEmpty) {
        final snap = _ClaudeCheckSnapshot(
          cfIp: cfIp,
          checkedAt: DateTime.now(),
          error: '未获取到 Claude 出口 IP，请确认代理已开启且可访问 claude.ai',
        );
        _cached = snap;
        _lastCheckedIpNum = checkedIpNum;
        _lastCheckedNode = checkedNode;
        if (mounted) setState(() => _data = snap);
        return;
      }

      // 成功拿到 Claude 出口 IP 后立即广播给驾驶舱总线，供路由追踪等卡片联动使用
      CockpitBus.setClaudeExitIp(claudeIp);

      // 出口 IP 只会发往风控服务一次，发送前再确认内核仍在运行
      if (_activeProxyPort() != proxyPort) return;

      Map<String, dynamic>? riskMap;
      try {
        final r = await dio.get<dynamic>(
          'https://ip.net.coffee/api/iprisk/${Uri.encodeComponent(claudeIp)}',
          cancelToken: cancelToken,
          options: Options(responseType: ResponseType.json),
        );
        final rawData = r.data;
        if (r.statusCode == 200 && rawData is Map<Object?, Object?>) {
          riskMap = Map<String, dynamic>.from(rawData);
        }
      } catch (_) {}
      if (!mounted || epoch != _checkEpoch) return;

      // 兜底：若 ip.net.coffee 暂时不可达，回退到 api.ipapi.is 解析基础风控与归属地
      if (riskMap == null) {
        try {
          final r = await dio.get<dynamic>(
            'https://api.ipapi.is/?q=${Uri.encodeComponent(claudeIp)}',
            cancelToken: cancelToken,
            options: Options(responseType: ResponseType.json),
          );
          final rawFallback = r.data;
          if (r.statusCode == 200 && rawFallback is Map<Object?, Object?>) {
            final m = Map<String, dynamic>.from(rawFallback);
            final rawAsn = m['asn'];
            final asnObj = rawAsn is Map<Object?, Object?>
                ? Map<String, dynamic>.from(rawAsn)
                : const <String, dynamic>{};
            final rawComp = m['company'];
            final compObj = rawComp is Map<Object?, Object?>
                ? Map<String, dynamic>.from(rawComp)
                : const <String, dynamic>{};
            final rawLoc = m['location'];
            final locObj = rawLoc is Map<Object?, Object?>
                ? Map<String, dynamic>.from(rawLoc)
                : const <String, dynamic>{};
            final cType = (compObj['type'] ?? asnObj['type'] ?? '')
                .toString()
                .toLowerCase();
            final fallbackCc = (locObj['country_code'] ?? '').toString().trim();
            riskMap = {
              'asn': asnObj['asn'],
              'asOrganization':
                  (compObj['name'] ?? asnObj['org'] ?? '').toString(),
              'company_type': cType,
              'isResidential': cType == 'isp',
              'is_datacenter': m['is_datacenter'] == true,
              'is_mobile': m['is_mobile'] == true,
              'is_vpn': _asBool(m['is_vpn']),
              'is_proxy': _asBool(m['is_proxy']),
              'is_tor': _asBool(m['is_tor']),
              'is_crawler': _asBool(m['is_crawler']),
              'is_abuser': _asBool(m['is_abuser']),
              'country': (locObj['country'] ?? '').toString(),
              'countryCode': fallbackCc.isNotEmpty ? fallbackCc : null,
              'city': (locObj['city'] ?? '').toString(),
            };
          }
        } catch (_) {}
      }
      if (!mounted || epoch != _checkEpoch) return;

      final rawCc = riskMap?['countryCode']?.toString().trim() ?? '';
      final cc = (rawCc.isNotEmpty ? rawCc : claudeLoc).toUpperCase();
      final restrictedName = _restrictedRegions[cc];
      final isRestricted = restrictedName != null;

      int? score;
      if (isRestricted) {
        score = 0;
      } else if (riskMap?['trust_score'] is num) {
        score = (riskMap!['trust_score'] as num).round().clamp(0, 100);
      }

      final asnRaw = riskMap?['asn'];
      final asnOrg = (riskMap?['asOrganization'] ?? riskMap?['company_name'] ?? '')
          .toString()
          .trim();
      final asnPrefix = asnRaw != null && '$asnRaw'.isNotEmpty
          ? ('$asnRaw'.toUpperCase().startsWith('AS') ? '$asnRaw' : 'AS$asnRaw')
          : '';
      final asnText = [asnPrefix, asnOrg].where((e) => e.isNotEmpty).join(' ');

      final locParts = [
        riskMap?['country']?.toString() ?? '',
        riskMap?['city']?.toString() ?? '',
      ].where((e) => e.isNotEmpty).toSet().toList();
      final locationText = locParts.isNotEmpty ? locParts.join(' · ') : cc;

      final aiVerdict = riskMap?['ai_verdict'];
      String? verdictText;
      if (aiVerdict is Map<Object?, Object?> && aiVerdict['label'] != null) {
        verdictText = aiVerdict['label'].toString();
      }

      final snap = _ClaudeCheckSnapshot(
        claudeIp: claudeIp,
        claudeLoc: cc,
        claudeColo: claudeColo,
        claudeLatencyMs: claudeRes.latencyMs,
        anthropicLatencyMs: anthropicRes.latencyMs,
        cfIp: cfIp,
        trustScore: score,
        restricted: isRestricted,
        restrictedReason: isRestricted
            ? '当前 Claude 出口位于 $restrictedName（受限区域），登录极易触发封号风控！'
            : null,
        ipTypeLabel: riskMap != null ? _formatIpType(riskMap) : '',
        asnText: asnText,
        locationText: locationText,
        isVpn: _asBool(riskMap?['is_vpn']),
        isProxy: _asBool(riskMap?['is_proxy']),
        isTor: _asBool(riskMap?['is_tor']),
        isCrawler: _asBool(riskMap?['is_crawler']),
        isAbuser: _asBool(riskMap?['is_abuser']),
        abuserScore: riskMap?['abuser_score']?.toString(),
        verdictText: verdictText,
        checkedAt: DateTime.now(),
      );
      _cached = snap;
      _lastCheckedIpNum = checkedIpNum;
      _lastCheckedNode = checkedNode;
      if (mounted) setState(() => _data = snap);
    } finally {
      if (identical(_activeDio, dio)) {
        _activeDio = null;
        _activeCancelToken = null;
      }
      _inFlightNode = null;
      dio.close(force: true);
      if (mounted) {
        setState(() => _loading = false);
        if (_pendingRecheck) {
          _pendingRecheck = false;
          if (ref.read(runTimeProvider) != null) {
            unawaited(_runCheck());
          }
        }
      }
    }
  }

  Color _scoreColor(int? score, bool restricted, bool isDark) {
    if (restricted) {
      return isDark ? const Color(0xFFFF4D6D) : const Color(0xFFE11D48);
    }
    if (score == null) return const Color(0xFF94A3B8);
    if (score >= 80) return isDark ? duiduiMintNeon : const Color(0xFF0D9488);
    if (score >= 50) {
      return isDark ? const Color(0xFF67C2CF) : const Color(0xFF0284C7);
    }
    if (score >= 25) {
      return isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);
    }
    return isDark ? const Color(0xFFFF4D6D) : const Color(0xFFE11D48);
  }

  Widget _buildRiskPill(
    BuildContext context, {
    required String label,
    required bool? flagged,
    required bool isDark,
  }) {
    final isDanger = flagged == true;
    final isSafe = flagged == false;
    final dotColor = isDanger
        ? const Color(0xFFFF4D6D)
        : (isSafe ? duiduiMintNeon : const Color(0xFF94A3B8));
    final valueText = isDanger ? '风险' : (isSafe ? '安全' : '未知');
    final bg = isDanger
        ? const Color(0x28FF4D6D)
        : (isDark ? const Color(0x7A0B1020) : const Color(0xFFF8FAFC));
    final border = isDanger
        ? const Color(0x70FF4D6D)
        : (isDark
              ? Colors.white.withValues(alpha: 0.09)
              : Colors.black.withValues(alpha: 0.07));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
              boxShadow: isDark
                  ? [
                      BoxShadow(
                        color: dotColor.withValues(alpha: 0.65),
                        blurRadius: 5,
                      ),
                    ]
                  : null,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '$label · $valueText',
            style: context.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w600,
              color: isDanger
                  ? (isDark
                        ? const Color(0xFFFF8FA3)
                        : const Color(0xFFBE123C))
                  : (isDark
                        ? Colors.white.withValues(alpha: 0.85)
                        : const Color(0xFF334155)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLatencyPill(
    BuildContext context, {
    required String host,
    required int? latencyMs,
    required bool isDark,
  }) {
    final ok = latencyMs != null;
    final color = !ok
        ? (isDark ? const Color(0xFFFF4D6D) : const Color(0xFFE11D48))
        : (latencyMs < 250
              ? (isDark ? duiduiMintNeon : const Color(0xFF0D9488))
              : (latencyMs < 550
                    ? (isDark
                          ? const Color(0xFF67C2CF)
                          : const Color(0xFF0284C7))
                    : (isDark
                          ? const Color(0xFFFBBF24)
                          : const Color(0xFFD97706))));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: isDark ? const Color(0x880A0F1E) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.10)
              : Colors.black.withValues(alpha: 0.06),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            host,
            style: context.textTheme.labelSmall?.copyWith(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.72)
                  : const Color(0xFF475569),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            ok ? '${latencyMs}ms' : '超时',
            style: context.textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  /// 核心未运行且尚无有效结果时的暗夜极光待机提示卡片
  Widget _buildStandbyCard(
    BuildContext context, {
    required bool isDark,
    String? lastError,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [
                  const Color(0xAA10172B),
                  duiduiSakuraPink.withValues(alpha: 0.08),
                  duiduiMintNeon.withValues(alpha: 0.09),
                ]
              : [
                  const Color(0xFFF8FAFC),
                  duiduiSakuraPink.withValues(alpha: 0.05),
                  duiduiMintNeon.withValues(alpha: 0.06),
                ],
        ),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.10)
              : Colors.black.withValues(alpha: 0.07),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(11),
              color: isDark
                  ? duiduiMintNeon.withValues(alpha: 0.12)
                  : duiduiMintNeon.withValues(alpha: 0.14),
              border: Border.all(
                color: isDark
                    ? duiduiMintNeon.withValues(alpha: 0.35)
                    : const Color(0xFF0D9488).withValues(alpha: 0.30),
              ),
            ),
            child: Icon(
              Icons.power_settings_new_rounded,
              size: 18,
              color: isDark ? duiduiMintGlow : const Color(0xFF0F766E),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '代理核心未启动，开启代理后将自动体检 Claude 出口与纯净度',
                  style: context.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.86)
                        : const Color(0xFF334155),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  lastError != null
                      ? '上次体检未获取到出口，开启代理后将自动复检'
                      : '开启代理后将自动体检；为避免暴露本机真实 IP，代理关闭时不会发起检测',
                  style: context.textTheme.labelSmall?.copyWith(
                    fontSize: 11,
                    color: context.colorScheme.onSurfaceVariant.withValues(
                      alpha: 0.78,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 监听节点切换 / IP 重检计数变化（800ms 防抖，且仅在核心运行时自动触发）
    ref.listen<int>(checkIpNumProvider, (prev, next) {
      if (prev == next) return;
      if (ref.read(runTimeProvider) == null) return;
      _scheduleAutoCheck(const Duration(milliseconds: 800));
    });

    // 监听代理核心从停止变为启动，延迟 600ms 自动触发体检
    ref.listen<bool>(runTimeProvider.select((s) => s != null), (prev, next) {
      if (prev == false && next) {
        _scheduleAutoCheck(const Duration(milliseconds: 600));
      } else if (prev == true && !next) {
        // 内核停止：取消进行中的体检与排队的自动复检，并清除过期的出口 IP 联动
        _refreshDebounce?.cancel();
        _pendingRecheck = false;
        _activeCancelToken?.cancel('core stopped');
        CockpitBus.setClaudeExitIp(null);
      }
    });

    final isRunning = ref.watch(runTimeProvider.select((s) => s != null));
    final isDark = context.colorScheme.brightness == Brightness.dark;
    final data = _data;
    final validData =
        (data != null && data.error == null && data.claudeIp.isNotEmpty)
        ? data
        : null;
    final hasValidData = validData != null;
    final score = validData?.trustScore;
    final sColor = _scoreColor(score, validData?.restricted ?? false, isDark);
    final flag = (validData != null && validData.claudeLoc.length == 2)
        ? utils.countryCodeToEmoji(validData.claudeLoc)
        : '🌐';
    final splitDiff = validData != null &&
        validData.claudeIp.isNotEmpty &&
        validData.cfIp.isNotEmpty &&
        validData.claudeIp != validData.cfIp;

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
                        duiduiBerryPink.withValues(alpha: 0.12),
                        const Color(0x0013192B),
                        duiduiMintNeon.withValues(alpha: 0.12),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 顶栏
                Row(
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        color: isDark
                            ? const Color(0xFF1A1E33)
                            : const Color(0xFFFFF4EE),
                        border: Border.all(
                          color: isDark
                              ? const Color(0x66D97757)
                              : const Color(0x4DD97757),
                          width: 1,
                        ),
                        boxShadow: isDark
                            ? const [
                                BoxShadow(
                                  color: Color(0x28D97757),
                                  blurRadius: 8,
                                  offset: Offset(0, 2),
                                ),
                              ]
                            : null,
                      ),
                      child: SvgPicture.asset(
                        'assets/svg/Claude.svg',
                        width: 17,
                        height: 17,
                        fit: BoxFit.contain,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                'Claude AI 出口与纯净度监测',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              MouseRegion(
                                cursor: SystemMouseCursors.click,
                                child: GestureDetector(
                                  onTap: () => unawaited(
                                    globalState.openUrl(
                                      'https://ip.net.coffee/claude/',
                                    ),
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? Colors.white.withValues(alpha: 0.06)
                                          : Colors.black.withValues(
                                              alpha: 0.05,
                                            ),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      'ip.net.coffee ↗',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: context
                                            .colorScheme
                                            .onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (data != null && (hasValidData || isRunning))
                            Text(
                              '检测时间 ${data.checkedAt.hour.toString().padLeft(2, '0')}:${data.checkedAt.minute.toString().padLeft(2, '0')}:${data.checkedAt.second.toString().padLeft(2, '0')}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.textTheme.labelSmall?.copyWith(
                                fontSize: 10.5,
                                color: context.colorScheme.onSurfaceVariant
                                    .withValues(alpha: 0.72),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        gradient: const LinearGradient(
                          colors: [Color(0xFFFF709E), duiduiBerryPink],
                        ),
                        boxShadow: isDark
                            ? [
                                BoxShadow(
                                  color: duiduiBerryPink.withValues(alpha: 0.35),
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
                          onTap: _loading || !isRunning ? null : _runCheck,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (_loading)
                                  const SizedBox(
                                    width: 12,
                                    height: 12,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                else
                                  const Icon(
                                    Icons.refresh_rounded,
                                    size: 14,
                                    color: Colors.white,
                                  ),
                                const SizedBox(width: 5),
                                Text(
                                  _loading ? '体检中' : '一键体检',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (!hasValidData && _loading)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            '正在检测 Claude 出口 IP 与 Trust Score…',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: context.textTheme.bodySmall?.copyWith(
                              color: context.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else if (!isRunning && !hasValidData)
                  _buildStandbyCard(
                    context,
                    isDark: isDark,
                    lastError: data?.error,
                  )
                else if (data?.error case final errorText?)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0x22FF4D6D),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0x55FF4D6D)),
                    ),
                    child: Text(
                      errorText,
                      style: context.textTheme.bodySmall?.copyWith(
                        color: isDark
                            ? const Color(0xFFFF8FA3)
                            : const Color(0xFFBE123C),
                      ),
                    ),
                  )
                else if (validData != null) ...[
                  if (validData.restricted &&
                      validData.restrictedReason != null) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0x28FF4D6D),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0x88FF4D6D)),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.warning_amber_rounded,
                            size: 16,
                            color: isDark
                                ? const Color(0xFFFF6B81)
                                : const Color(0xFFE11D48),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              validData.restrictedReason!,
                              style: context.textTheme.labelMedium?.copyWith(
                                color: isDark
                                    ? const Color(0xFFFF9EB0)
                                    : const Color(0xFFBE123C),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  LayoutBuilder(
                    builder: (_, box) {
                      final wide = box.maxWidth >= 620;
                      final scoreCard = Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0x880B1020)
                              : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.08)
                                : Colors.black.withValues(alpha: 0.06),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Claude 信任评分 (Trust Score)',
                              style: context.textTheme.labelSmall?.copyWith(
                                color: context.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  score != null ? '$score' : '—',
                                  style: TextStyle(
                                    fontSize: 34,
                                    fontWeight: FontWeight.w800,
                                    height: 1.0,
                                    color: sColor,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                    shadows: isDark && score != null
                                        ? [
                                            Shadow(
                                              color: sColor.withValues(
                                                alpha: 0.45,
                                              ),
                                              blurRadius: 12,
                                            ),
                                          ]
                                        : null,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  margin: const EdgeInsets.only(bottom: 4),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: sColor.withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: sColor.withValues(alpha: 0.45),
                                    ),
                                  ),
                                  child: Text(
                                    validData.restricted
                                        ? '受限区域'
                                        : (score != null
                                              ? _scoreLabel(score)
                                              : '无评分'),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: sColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            // 0~100 霓虹信任评分仪表条
                            LayoutBuilder(
                              builder: (_, bar) {
                                final pct =
                                    ((score ?? 0).clamp(0, 100)) / 100.0;
                                final maxTrack = (bar.maxWidth - 10).clamp(
                                  0.0,
                                  double.infinity,
                                );
                                final knobX = (maxTrack * pct).clamp(
                                  0.0,
                                  maxTrack,
                                );
                                return SizedBox(
                                  height: 12,
                                  child: Stack(
                                    alignment: Alignment.centerLeft,
                                    children: [
                                      Container(
                                        height: 6,
                                        decoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(999),
                                          gradient: const LinearGradient(
                                            colors: [
                                              Color(0xFFFF4D6D),
                                              Color(0xFFFBBF24),
                                              Color(0xFF67C2CF),
                                              duiduiMintNeon,
                                            ],
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        left: knobX,
                                        child: Container(
                                          width: 10,
                                          height: 10,
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: sColor,
                                              width: 2.2,
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: sColor.withValues(
                                                  alpha: 0.7,
                                                ),
                                                blurRadius: 6,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                            const SizedBox(height: 6),
                            Text(
                              validData.restricted
                                  ? '建议立刻切换到美/日/欧纯净节点'
                                  : (score != null
                                        ? _scoreComment(score)
                                        : '已获取出口 IP，暂未返回评分'),
                              style: context.textTheme.labelSmall?.copyWith(
                                fontSize: 11,
                                color: context.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      );

                      final detailCol = Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 出口 IP（点击复制）+ CF 节点 + 属性 + 追踪跃点联动按钮
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Tooltip(
                                message: '点击复制 Claude 出口 IP',
                                child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(8),
                                    onTap: () {
                                      unawaited(
                                        Clipboard.setData(
                                          ClipboardData(
                                            text: validData.claudeIp,
                                          ),
                                        ),
                                      );
                                      globalState.showNotifier(
                                        '已复制 Claude 出口 IP：${validData.claudeIp}',
                                      );
                                    },
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                        vertical: 2,
                                      ),
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          maxWidth: 280,
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Flexible(
                                              child: EmojiText(
                                                '$flag ${validData.claudeIp}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: context
                                                    .textTheme
                                                    .titleSmall
                                                    ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      fontFeatures: const [
                                                        FontFeature.tabularFigures(),
                                                      ],
                                                    ),
                                              ),
                                            ),
                                            const SizedBox(width: 5),
                                            Icon(
                                              Icons.copy_rounded,
                                              size: 12,
                                              color: context
                                                  .colorScheme
                                                  .onSurfaceVariant
                                                  .withValues(alpha: 0.72),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              if (validData.claudeColo.isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: duiduiMintNeon.withValues(
                                      alpha: 0.14,
                                    ),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    'CF ${validData.claudeColo}',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: isDark
                                          ? duiduiMintGlow
                                          : const Color(0xFF0F766E),
                                    ),
                                  ),
                                ),
                              if (validData.ipTypeLabel.isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: duiduiSakuraPink.withValues(
                                      alpha: 0.16,
                                    ),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: duiduiSakuraPink.withValues(
                                        alpha: 0.4,
                                      ),
                                    ),
                                  ),
                                  child: Text(
                                    validData.ipTypeLabel,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: isDark
                                          ? const Color(0xFFFF85A1)
                                          : duiduiBerryPink,
                                    ),
                                  ),
                                ),
                              Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(999),
                                  onTap: () {
                                    CockpitBus.requestTrace(
                                      validData.claudeIp,
                                      ruleMode: false,
                                    );
                                    globalState.showNotifier(
                                      '已将 Claude 出口 IP 发往下方路由追踪',
                                    );
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: duiduiMintNeon.withValues(
                                        alpha: isDark ? 0.14 : 0.12,
                                      ),
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: isDark
                                            ? duiduiMintNeon.withValues(
                                                alpha: 0.45,
                                              )
                                            : const Color(
                                                0xFF0D9488,
                                              ).withValues(alpha: 0.40),
                                        width: 1,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.route_rounded,
                                          size: 11.5,
                                          color: isDark
                                              ? duiduiMintGlow
                                              : const Color(0xFF0F766E),
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          '追踪跃点 ↘',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                            color: isDark
                                                ? duiduiMintGlow
                                                : const Color(0xFF0F766E),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Text(
                            [
                              if (validData.locationText.isNotEmpty)
                                validData.locationText,
                              if (validData.asnText.isNotEmpty)
                                validData.asnText,
                            ].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.textTheme.bodySmall?.copyWith(
                              color: context.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 10),
                          // 可用性延迟
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              _buildLatencyPill(
                                context,
                                host: 'claude.ai',
                                latencyMs: validData.claudeLatencyMs,
                                isDark: isDark,
                              ),
                              _buildLatencyPill(
                                context,
                                host: 'anthropic.com',
                                latencyMs: validData.anthropicLatencyMs,
                                isDark: isDark,
                              ),
                              if (splitDiff)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0x2267C2CF),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    '分流独立出口 (CF: ${validData.cfIp})',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: isDark
                                          ? const Color(0xFF96E2E8)
                                          : const Color(0xFF0E7490),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          // 五项安全风险标签
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              _buildRiskPill(
                                context,
                                label: 'VPN',
                                flagged: validData.isVpn,
                                isDark: isDark,
                              ),
                              _buildRiskPill(
                                context,
                                label: '代理',
                                flagged: validData.isProxy,
                                isDark: isDark,
                              ),
                              _buildRiskPill(
                                context,
                                label: 'Tor',
                                flagged: validData.isTor,
                                isDark: isDark,
                              ),
                              _buildRiskPill(
                                context,
                                label: '爬虫',
                                flagged: validData.isCrawler,
                                isDark: isDark,
                              ),
                              _buildRiskPill(
                                context,
                                label: '滥用',
                                flagged: validData.isAbuser,
                                isDark: isDark,
                              ),
                            ],
                          ),
                        ],
                      );

                      if (wide) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 9, child: scoreCard),
                            const SizedBox(width: 16),
                            Expanded(flex: 14, child: detailCol),
                          ],
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          scoreCard,
                          const SizedBox(height: 12),
                          detailCol,
                        ],
                      );
                    },
                  ),
                ] else
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            '准备检测 Claude 出口 IP 与纯净度…',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: context.textTheme.bodySmall?.copyWith(
                              color: context.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

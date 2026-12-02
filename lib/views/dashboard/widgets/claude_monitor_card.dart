import 'dart:async';
import 'dart:io';

import 'package:bett_box/common/common.dart';
import 'package:bett_box/state.dart';
import 'package:bett_box/widgets/widgets.dart';
import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:material_ui/material_ui.dart';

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
class ClaudeMonitorCard extends StatefulWidget {
  const ClaudeMonitorCard({super.key});

  @override
  State<ClaudeMonitorCard> createState() => _ClaudeMonitorCardState();
}

class _ClaudeMonitorCardState extends State<ClaudeMonitorCard> {
  static _ClaudeCheckSnapshot? _cached;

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

  @override
  void initState() {
    super.initState();
    if (_cached == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_runCheck());
      });
    }
  }

  Dio _createProxyDio({Duration timeout = const Duration(seconds: 9)}) {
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
        client.findProxy = BettboxHttpOverrides.handleFindProxy;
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
  ) async {
    final sw = Stopwatch()..start();
    try {
      final res = await dio.get<String>(
        url,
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
    setState(() => _loading = true);
    final dio = _createProxyDio();
    try {
      final results = await Future.wait([
        _fetchTrace(dio, 'https://claude.ai/cdn-cgi/trace'),
        _fetchTrace(dio, 'https://www.anthropic.com/cdn-cgi/trace'),
        _fetchTrace(dio, 'https://1.1.1.1/cdn-cgi/trace'),
      ]);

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
        if (mounted) setState(() => _data = snap);
        return;
      }

      Map<String, dynamic>? riskMap;
      try {
        final r = await dio.get<dynamic>(
          'https://ip.net.coffee/api/iprisk/${Uri.encodeComponent(claudeIp)}',
          options: Options(responseType: ResponseType.json),
        );
        if (r.statusCode == 200 && r.data is Map) {
          riskMap = Map<String, dynamic>.from(r.data as Map);
        }
      } catch (_) {}

      // 兜底：若 ip.net.coffee 暂时不可达，回退到 api.ipapi.is 解析基础风控与归属地
      if (riskMap == null) {
        try {
          final r = await dio.get<dynamic>(
            'https://api.ipapi.is/?q=${Uri.encodeComponent(claudeIp)}',
            options: Options(responseType: ResponseType.json),
          );
          if (r.statusCode == 200 && r.data is Map) {
            final m = Map<String, dynamic>.from(r.data as Map);
            final asnObj = m['asn'] is Map
                ? Map<String, dynamic>.from(m['asn'] as Map)
                : const <String, dynamic>{};
            final compObj = m['company'] is Map
                ? Map<String, dynamic>.from(m['company'] as Map)
                : const <String, dynamic>{};
            final locObj = m['location'] is Map
                ? Map<String, dynamic>.from(m['location'] as Map)
                : const <String, dynamic>{};
            final cType = (compObj['type'] ?? asnObj['type'] ?? '')
                .toString()
                .toLowerCase();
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
              'countryCode': (locObj['country_code'] ?? '').toString(),
              'city': (locObj['city'] ?? '').toString(),
            };
          }
        } catch (_) {}
      }

      final cc = (riskMap?['countryCode']?.toString() ?? claudeLoc).toUpperCase();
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
      if (aiVerdict is Map && aiVerdict['label'] != null) {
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
      if (mounted) setState(() => _data = snap);
    } finally {
      dio.close(force: true);
      if (mounted) setState(() => _loading = false);
    }
  }

  Color _scoreColor(int? score, bool restricted) {
    if (restricted) return const Color(0xFFFF4D6D);
    if (score == null) return const Color(0xFF94A3B8);
    if (score >= 80) return duiduiMintNeon;
    if (score >= 50) return const Color(0xFF67C2CF);
    if (score >= 25) return const Color(0xFFFBBF24);
    return const Color(0xFFFF4D6D);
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
                  ? const Color(0xFFFF8FA3)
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
        ? const Color(0xFFFF4D6D)
        : (latencyMs < 250
              ? duiduiMintNeon
              : (latencyMs < 550
                    ? const Color(0xFF67C2CF)
                    : const Color(0xFFFBBF24)));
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

  @override
  Widget build(BuildContext context) {
    final isDark = context.colorScheme.brightness == Brightness.dark;
    final data = _data;
    final score = data?.trustScore;
    final sColor = _scoreColor(score, data?.restricted ?? false);
    final flag = (data != null && data.claudeLoc.length == 2)
        ? utils.countryCodeToEmoji(data.claudeLoc)
        : '🌐';
    final splitDiff = data != null &&
        data.claudeIp.isNotEmpty &&
        data.cfIp.isNotEmpty &&
        data.claudeIp != data.cfIp;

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
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(9),
                        gradient: const LinearGradient(
                          colors: [duiduiBerryPink, duiduiSakuraPink],
                        ),
                      ),
                      child: const Icon(
                        Icons.verified_user_rounded,
                        size: 16,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                'Claude AI 出口与纯净度监测',
                                style: context.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 8),
                              GestureDetector(
                                onTap: () => globalState.openUrl(
                                  'https://ip.net.coffee/claude/',
                                ),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? Colors.white.withValues(alpha: 0.06)
                                        : Colors.black.withValues(alpha: 0.05),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    'ip.net.coffee ↗',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: context.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (data != null)
                            Text(
                              '检测时间 ${data.checkedAt.hour.toString().padLeft(2, '0')}:${data.checkedAt.minute.toString().padLeft(2, '0')}:${data.checkedAt.second.toString().padLeft(2, '0')}',
                              style: context.textTheme.labelSmall?.copyWith(
                                fontSize: 10.5,
                                color: context.colorScheme.onSurfaceVariant
                                    .withValues(alpha: 0.72),
                              ),
                            ),
                        ],
                      ),
                    ),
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
                          onTap: _loading ? null : _runCheck,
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
                if (data == null && _loading)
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
                        Text(
                          '正在检测 Claude 出口 IP 与 Trust Score…',
                          style: context.textTheme.bodySmall?.copyWith(
                            color: context.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  )
                else if (data?.error != null)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0x22FF4D6D),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0x55FF4D6D)),
                    ),
                    child: Text(
                      data!.error!,
                      style: context.textTheme.bodySmall?.copyWith(
                        color: const Color(0xFFFF8FA3),
                      ),
                    ),
                  )
                else if (data != null) ...[
                  if (data.restricted && data.restrictedReason != null) ...[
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
                          const Icon(
                            Icons.warning_amber_rounded,
                            size: 16,
                            color: Color(0xFFFF6B81),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              data.restrictedReason!,
                              style: context.textTheme.labelMedium?.copyWith(
                                color: const Color(0xFFFF9EB0),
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
                                    data.restricted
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
                                final knobX = maxTrack * pct;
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
                              data.restricted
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
                          // 出口 IP + 地区 + 属性
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                '$flag ${data.claudeIp}',
                                style: context.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              if (data.claudeColo.isNotEmpty)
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
                                    'CF ${data.claudeColo}',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: isDark
                                          ? duiduiMintGlow
                                          : const Color(0xFF0F766E),
                                    ),
                                  ),
                                ),
                              if (data.ipTypeLabel.isNotEmpty)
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
                                    data.ipTypeLabel,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: isDark
                                          ? const Color(0xFFFF85A1)
                                          : duiduiBerryPink,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Text(
                            [
                              if (data.locationText.isNotEmpty)
                                data.locationText,
                              if (data.asnText.isNotEmpty) data.asnText,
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
                                latencyMs: data.claudeLatencyMs,
                                isDark: isDark,
                              ),
                              _buildLatencyPill(
                                context,
                                host: 'anthropic.com',
                                latencyMs: data.anthropicLatencyMs,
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
                                    '分流独立出口 (CF: ${data.cfIp})',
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
                                flagged: data.isVpn,
                                isDark: isDark,
                              ),
                              _buildRiskPill(
                                context,
                                label: '代理',
                                flagged: data.isProxy,
                                isDark: isDark,
                              ),
                              _buildRiskPill(
                                context,
                                label: 'Tor',
                                flagged: data.isTor,
                                isDark: isDark,
                              ),
                              _buildRiskPill(
                                context,
                                label: '爬虫',
                                flagged: data.isCrawler,
                                isDark: isDark,
                              ),
                              _buildRiskPill(
                                context,
                                label: '滥用',
                                flagged: data.isAbuser,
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
                            SizedBox(width: 248, child: scoreCard),
                            const SizedBox(width: 16),
                            Expanded(child: detailCol),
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
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

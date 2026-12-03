/**
 * 怼怼云专属白名单托管脚本 (DuiduiCloud Whitelist Managed Script)
 * 基于「白名单怼怼好宝贝」防风控分流与独立 DoH 隔离架构深度定制
 *
 * 原覆写框架参考：@AIsouler https://github.com/AIsouler/MyClash
 * 分流图标集：@aaANDkk https://github.com/aaANDkk/Qure_Style_SVG
 * 离线与远程规则集：@appshubcc https://github.com/appshubcc/bett-rules
 */

const Compatible_With_Bettbox = { ruleOptionsEnable: true };

const ruleOptionsEnable = {
  '手动选择': true,
  '自动选择': false,

  // 核心 AI 与高敏防风控独立分组
  'Claude': true,
  'ChatGPT': true,
  'Gemini': true,
  'Apple AI': true,
  'PayPal': true,
  'Bybit': true,

  // 海外高频平台与流媒体
  'Google': true,
  'GitHub': true,
  'Telegram': true,
  'Twitter': true,
  'Meta': true,
  'TikTok': true,
  'YouTube': true,
  '国外流媒体': true,

  // 国内可切地区生态、游戏与苹果日常（默认直连，按需一键切区）
  '哔哩哔哩': true,
  '小红书': true,
  '抖音': true,
  '游戏': true,
  'Apple': true,
  'Speedtest': true,

  // 可选扩展分组（按需在托管选项齿轮中开启）
  'FCM': false,
  'Microsoft': false,
  'Crypto': false,
  'AdBlock': true,

  // 全局行为开关（与托管选项面板保持 100% 兼容）
  '极简国内外分流模式': false,
  '生成地区自动选择组': false,
  '隐藏地区手动选择组': false,
  '分流组添加所有节点': false,
  '生成高低倍率组': false,
  '过滤低倍率节点': false,
  '过滤高倍率节点': false,
  '过滤非地区节点': true,
  '禁用内核QUIC流量': false,
  '优先连接IPv6节点': false,
};

const iconBaseUrl = 'https://cdn.jsdelivr.net/gh/appshubcc/Qure_Style_SVG@main/icon/svg/';
const ruleSetBaseUrl = 'https://cdn.jsdelivr.net/gh/appshubcc/bett-rules@meta/geo/';
const directTestUrl = 'http://dns.alidns.com';

const ruleProviderCommonDomain = {
  type: 'http',
  format: 'mrs',
  interval: 86400,
  behavior: 'domain',
};

const ruleProviderCommonIpcidr = {
  type: 'http',
  format: 'mrs',
  interval: 86400,
  behavior: 'ipcidr',
};

function domainProvider(tag, fileName = tag) {
  return {
    ...ruleProviderCommonDomain,
    url: `${ruleSetBaseUrl}geosite/${tag}.mrs`,
    path: `./ruleset/${fileName}.mrs`,
    'path-in-bundle': `geo/geosite/${tag}.mrs`,
  };
}

function ipProvider(tag, fileName = `${tag}_ip`) {
  return {
    ...ruleProviderCommonIpcidr,
    url: `${ruleSetBaseUrl}geoip/${tag}.mrs`,
    path: `./ruleset/${fileName}.mrs`,
    'path-in-bundle': `geo/geoip/${tag}.mrs`,
  };
}

// 1. 置顶本机直连、系统证书验签、扫码通行密钥与遥测拦截
const prefixRules = [
  'RULE-SET,private,DIRECT',
  'RULE-SET,private_ip,DIRECT,no-resolve',
  'PROCESS-PATH-REGEX,^/Applications/UURemote\\.app/,DIRECT',
  'PROCESS-NAME,UURemote,DIRECT',
  'PROCESS-PATH-REGEX,^/Applications/APTV\\.app/,DIRECT',
  'PROCESS-NAME,APTV,DIRECT',

  // macOS 系统证书验签与公证直连（避免打开 App 卡顿）
  'PROCESS-NAME,trustd,DIRECT',
  'PROCESS-NAME,syspolicyd,DIRECT',
  'DOMAIN,ocsp.apple.com,DIRECT',
  'DOMAIN,ocsp2.apple.com,DIRECT',
  'DOMAIN,valid.apple.com,DIRECT',
  'DOMAIN,crl.apple.com,DIRECT',
  'DOMAIN,certs.apple.com,DIRECT',
  'DOMAIN,suconfig.apple.com,DIRECT',

  // 扫码通行密钥 (Passkey / WebAuthn caBLE)：苹果通道必须直连，谷歌通道强制 TCP 走代理
  'DOMAIN-SUFFIX,cable.auth.com,DIRECT',
  'AND,((NETWORK,UDP),(DOMAIN-SUFFIX,ua5v.com)),REJECT',
  'DOMAIN-SUFFIX,ua5v.com,默认代理',

  // 拦截 Antigravity / Gemini 桌面端与 CLI 向 play.googleapis.com 异常上报遥测日志
  'AND,((DOMAIN,play.googleapis.com),(OR,((PROCESS-PATH-REGEX,^/Applications/Antigravity\\.app/),(PROCESS-PATH-REGEX,^/Applications/Gemini\\.app/),(PROCESS-NAME,Antigravity),(PROCESS-NAME,Gemini),(PROCESS-NAME,language_server),(PROCESS-NAME,antigravity),(PROCESS-NAME,agy)))),REJECT',
];

// 国内白名单（置于小红书/抖音/B站/游戏/Apple 分流之后，确保可切区服务不被提前截胡）
const directRules = [
  'RULE-SET,geolocation-cn,直连',
  'RULE-SET,cn,直连',
  'RULE-SET,jd,直连',
  'RULE-SET,microsoft_cn,直连',
  'RULE-SET,apple_cn,直连',
  'RULE-SET,games_cn,直连',
  'RULE-SET,nvidia_cn,直连',
  'RULE-SET,synology,直连',
];

const directDnsRuleProviders = directRules.map((rule) => rule.split(',')[1]);

const excludeFilter =
  /群|返利|循环|官网|客服|网站|网址|获取|订阅|流量|到期|机场|下次|版本|官址|备用|过期|已用|联系|邮箱|工单|贩卖|通知|倒卖|防止|国内|地址|频道|电报|无法|说明|提示|访问|支持|教程|关注|更新|作者|加入|超时|收藏|优惠|福利|邀请|好友|失联|选择|剩余|公益|发布|DIZTNA|通路|登录|禁止|定时|渠道|牢记|永久|余额|阁下|本站|刷新|导航|建议|重置|以下|过滤|⚠️|@|t\.me\/\+|\bexpire\b|\bhttps?:\/\/|\.com|\btraffic\b/iu;

const blockQuicRules = ['AND,((NETWORK,UDP),(DST-PORT,443)),REJECT'];

// 家宽/住宅/静态/ISP 节点识别（在各地区策略组内自动置顶，AI 选美国即优先命中最稳家宽）
const residentialNodeRegex =
  /家宽|住宅|静态|原生|双ISP|(?<![A-Za-z])(?:ISP|ATT|AT&T|RES|STATIC)(?![A-Za-z])|🏠/iu;

const udpOptionalProxyTypes = new Set([
  'ss',
  'ssr',
  'socks5',
  'vmess',
  'vless',
  'trojan',
  'wireguard',
  'gost-relay',
  'mieru',
  'anytls',
  'masque',
  'trusttunnel',
  'tailscale',
  'zerotier',
  'easytier',
]);

const directProxies = [
  {
    name: '🇨🇳 直连 | IPv4优先',
    type: 'direct',
    'ip-version': 'ipv4-prefer',
  },
  {
    name: '🇨🇳 直连 | IPv6优先',
    type: 'direct',
    'ip-version': 'ipv6-prefer',
  },
];

const regionDefinitions = [
  {
    name: '香港',
    flag: '🇭🇰',
    regex: /🇭🇰|香港|九龙|新界|(?<![A-Za-z])(?:HKG?|HKT|HKBN|HGC|CMI)(?![A-Za-z])|hong\s*kong/i,
    icon: `${iconBaseUrl}flag/Hong_Kong.svg`,
    default: true,
  },
  {
    name: '日本',
    flag: '🇯🇵',
    regex: /🇯🇵|日本|东京|大阪|京都|埼玉|千叶|名古屋|福冈|札幌|冲绳|(?<![A-Za-z])(?:JPN?|NRT|KIX|TYO)(?![A-Za-z])|japan|tokyo|osaka/i,
    icon: `${iconBaseUrl}flag/Japan.svg`,
    default: true,
  },
  {
    name: '美国',
    flag: '🇺🇸',
    regex:
      /🇺🇸|美国|硅谷|纽约|洛杉矶|旧金山|圣何塞|圣克拉拉|西雅图|芝加哥|达拉斯|休斯顿|迈阿密|波士顿|华盛顿|拉斯维加斯|弗吉尼亚|俄勒冈|凤凰城|亚特兰大|圣地亚哥|丹佛|阿什本|新泽西|(?<![A-Za-z])(?:USA?|LAX|SJC|NYC|SEA|ORD|DFW|IAD|MIA|ATL)(?![A-Za-z])|silicon\s*valley|santa\s*clara|new\s*york|los\s*angeles|san\s*jose|san\s*francisco|seattle|chicago|dallas|virginia|oregon|phoenix|atlanta|miami|america|united\s*states/i,
    icon: `${iconBaseUrl}flag/United_States.svg`,
    default: true,
  },
  {
    name: '新加坡',
    flag: '🇸🇬',
    regex: /🇸🇬|新加坡|狮城|(?<![A-Za-z])(?:SGP?|SIN)(?![A-Za-z])|singapore/i,
    icon: `${iconBaseUrl}flag/Singapore.svg`,
    default: true,
  },
  {
    name: '台湾',
    flag: '🇹🇼',
    regex: /🇹🇼|台湾|台北|高雄|彰化|台中|新北|台南|桃园|新竹|(?<![A-Za-z])(?:TWN?|TPE|HINET)(?![A-Za-z])|taiwan|taipei/i,
    icon: `${iconBaseUrl}flag/China_Taiwan.svg`,
    default: true,
  },
  {
    name: '韩国',
    flag: '🇰🇷',
    regex:
      /🇰🇷|(?<!北)(?:韩国|南韩)|首尔|汉城|仁川|春川|釜山|大邱|大田|光州|济州|(?<![A-Za-z])(?:KR|KOR|ICN|(?i:(?<!north\s*)korean?|seoul|incheon|chuncheon|busan|pusan|jeju))(?![A-Za-z])/,
    icon: `${iconBaseUrl}flag/South_Korea.svg`,
    default: false,
  },
];

const customRegionDefinitions =
  typeof bettboxCustomRegions !== 'undefined' && Array.isArray(bettboxCustomRegions)
    ? bettboxCustomRegions
      .filter((r) => r && typeof r.name === 'string' && typeof r.regex === 'string')
      .map((r) => {
        let reg;
        try {
          const match = r.regex.match(/^\/(.+)\/([a-z]*)$/i);
          const source = match ? match[1] : r.regex.trim();
          if (!source) throw new SyntaxError('empty pattern');
          reg = new RegExp(source, `${match ? match[2].replace(/[gyi]/gi, '') : ''}i`);
        } catch {
          reg = new RegExp(RegExp.escape(r.name), 'i');
        }
        return {
          name: r.name,
          regex: reg,
          icon: typeof r.icon === 'string' && r.icon ? r.icon : `${iconBaseUrl}common/Airport.svg`,
        };
      })
    : [];

const allAvailableRegions = [...regionDefinitions, ...customRegionDefinitions];

const enabledRegionNames =
  typeof bettboxRegions !== 'undefined' && Array.isArray(bettboxRegions) ? new Set(bettboxRegions) : null;
const activeRegionDefinitions = allAvailableRegions.filter((region) =>
  enabledRegionNames ? enabledRegionNames.has(region.name) : region.default,
);

const lowRateRegionName = '低倍率节点';
const highRateRegionName = '高倍率节点';

const rateRegionDefinitions = [
  {
    name: lowRateRegionName,
    regex:
      /^(?!.*(?:剩|期)).*(?:(?<![\d.])0(?:\.[0-5]|[*×✕✖⨯⨉倍]|x(?![A-Za-z])))|(?:(?:[*×✕✖⨯⨉]|(?<![A-Za-z])x)0(?:\.[0-5]\d*)?(?![\d.]))|^(?!.*(?:客户端|软件)).*下载|低倍|免费|(?<![A-Za-z])free(?![A-Za-z])/i,
    icon: `${iconBaseUrl}common/Available.svg`,
  },
  {
    name: highRateRegionName,
    regex:
      /(?:(?:[*×✕✖⨯⨉]|(?<![A-Za-z])x)(?:[2-9]\d*|[1-9]\d+)(?:\.\d+)?)|(?:(?<![\d.])(?:[2-9]\d*|[1-9]\d+)(?:\.\d+)?(?:倍|[*×✕✖⨯⨉]|x(?![A-Za-z])))/i,
    icon: `${iconBaseUrl}common/Airport.svg`,
  },
];

const allRegionDefinitions = [...activeRegionDefinitions, ...rateRegionDefinitions];

const baseRuleProviders = {
  private: domainProvider('private'),
  private_ip: ipProvider('private', 'private_ip'),
  games_cn: domainProvider('category-games@cn', 'category-games@cn'),
  games_download_cn: domainProvider('category-game-platforms-download@cn', 'category-game-platforms-download@cn'),
  apple_cn: domainProvider('apple@cn', 'apple@cn'),
  nvidia_cn: domainProvider('nvidia@cn', 'nvidia@cn'),
  synology: domainProvider('synology'),
  microsoft_cn: domainProvider('microsoft@cn', 'microsoft@cn'),
  jd: domainProvider('jd'),
  'geolocation-cn': domainProvider('geolocation-cn'),
  cn: domainProvider('cn'),
  cn_ip: ipProvider('cn', 'cn_ip'),
  'geolocation-!cn': domainProvider('geolocation-!cn'),
  fakeip_filter: domainProvider('fakeip-filter', 'fakeip-filter'),
  connectcheck: domainProvider('connectivity-check', 'connectivity-check'),
  douyin: domainProvider('douyin'),
};

const groupBaseOption = {
  url: 'http://www.gstatic.com/generate_204',
  'max-failed-times': 3,
  'empty-fallback': 'REJECT',
};

const selectBaseOption = {
  ...groupBaseOption,
  type: 'select',
};

const urlTestBaseOption = {
  ...groupBaseOption,
  type: 'url-test',
  interval: 600,
  lazy: true,
  tolerance: 50,
  'exclude-type': 'DIRECT',
  icon: `${iconBaseUrl}common/Auto.svg`,
  hidden: true,
};

const baseGroups = [
  {
    name: '手动选择',
    baseOption: selectBaseOption,
    includeAll: true,
    icon: `${iconBaseUrl}common/Static.svg`,
  },
  {
    name: '自动选择',
    baseOption: urlTestBaseOption,
    includeAll: true,
    icon: `${iconBaseUrl}common/Auto.svg`,
  },
];

const rejectGroupProxies = ['REJECT', 'PASS', '直连', '默认代理'];
const nonHkRegionPriority = ['美国', '台湾', '新加坡', '日本'];
const bybitRegionPriority = ['台湾', '其他节点', '默认代理'];

// =======================================================
// AI 与海外高敏服务专属域名清单（用于精准分流 + 独立加密 DoH 解析隔离）
// =======================================================

const claudeCoreSuffixes = [
  'anthropic.com',
  'claude.ai',
  'claude.com',
  'clau.de',
  'claudemcpclient.com',
  'claudemcpcontent.com',
  'claudeusercontent.com',
  'antspace.dev',
  'claudepages.dev',
  'claude.site',
  'claude.new',
  'claude.app',
  'claude.dev',
  'ant.dev',
  'anthropic.team',
  'claudeacademy.com',
  'claudestudio.com',
  'chatbotclaude.com',
  'modelcontextprotocol.io',
];

const claudeSupportSuffixes = [
  'stripe.com',
  'stripe.network',
  'stripecdn.com',
  'withpersona.com',
  'frompersona.com',
  'hcaptcha.com',
  'sift.com',
  'siftscience.com',
  'sentry.io',
  'sentry-cdn.com',
  'statsigapi.net',
  'statsig.com',
  'statsigcdn.com',
  'featuregates.org',
  'featureassets.org',
  'prodregistryv2.org',
  'browser-intake-us5-datadoghq.com',
  'us5.datadoghq.com',
  'datadog.pool.ntp.org',
  'growthbook.io',
  'segment.com',
  'segment.io',
  'intercom.com',
  'intercom.io',
  'intercomcdn.com',
  'intercomcdn.eu',
  'intercom-sheets.com',
  'intercom-reporting.com',
  'intercom.help',
  'intercomassets.com',
];

const claudeExactDomains = [
  'servd-anthropic-website.b-cdn.net',
  'anthropic.com.cdn.cloudflare.net',
  'anthropic.auth0.com',
  'anthropic-com.ghost.io',
  'challenges.cloudflare.com',
  'maps.googleapis.com',
  'browser-intake-us3-datadoghq.com',
  'browser-intake-ap1-datadoghq.com',
  'browser-intake-ap2-datadoghq.com',
  'browser-intake-datadoghq.eu',
  'browser-intake-ddog-gov.com',
  'cdn.usefathom.com',
  'embedded-dashboards.metronome.com',
];

const chatgptSuffixes = [
  'openai.com',
  'chatgpt.com',
  'chat.com',
  'sora.com',
  'oaistatic.com',
  'oaiusercontent.com',
  'crixet.com',
  'chatgpt.site',
  'openai.org',
  'oaistatsig.com',
  'openaimerge.com',
  'chatgpt-staging.com',
  'ai.com',
  'openai.com.cdn.cloudflare.net',
  'webpubsub.azure.com',
  'client-api.arkoselabs.com',
  'chatgpt.livekit.cloud',
  'host.livekit.cloud',
  'turn.livekit.cloud',
  'browser-intake-datadoghq.com',
];

const chatgptExactDomains = [
  'openaiassets.blob.core.windows.net',
  'openaicom.imgix.net',
  'openaiapi-site.azureedge.net',
  'production-openaicom-storage.azureedge.net',
  'openaicomproductionae4b.blob.core.windows.net',
  'openaicom-api-bdcpf8c6d2e9atf6.z01.azurefd.net',
  'openai-api.arkoselabs.com',
  'o33249.ingest.sentry.io',
  'o33249.ingest.us.sentry.io',
  'openai.qualtrics.com',
];

const geminiSuffixes = [
  'antigravity.google',
  'antigravity.goog',
  'antigravity-unleash.goog',
  'cloudcode-pa.googleapis.com',
  'ai.studio',
  'aistudio.google.com',
  'gemini.google',
  'gemini.google.com',
  'deepmind.com',
  'deepmind.google',
  'generativeai.google',
  'notebook.google',
  'notebook.google.com',
  'notebooklm.google',
  'notebooklm.google.com',
  'jules.google',
  'jules.google.com',
  'labs.google',
  'labs.google.com',
  'flow.google',
  'flow.google.com',
  'opal.google',
  'opal.google.com',
  'gemma.ai',
  'grok.com',
  'x.ai',
  'grok.x.com',
  'grokbot.com',
  'grokipedia.com',
];

const geminiExactDomains = [
  'auth.cloud.goog',
  'antigravity.googleapis.com',
  'antigravity-pa.googleapis.com',
  'daily-cloudcode-pa.googleapis.com',
  'daily-cloudcode-pa.sandbox.googleapis.com',
  'jetski-webchannel.googleapis.com',
  'cloudaicompanion.googleapis.com',
  'aicode.googleapis.com',
  'aida.googleapis.com',
  'ai.google.dev',
  'makersuite.google.com',
  'bard.google.com',
  'gemini.gstatic.com',
  'geminiweb-pa.clients6.google.com',
  'geminiweb-pa.clients.google.com',
  'robinfrontend-pa.googleapis.com',
  'geller-pa.googleapis.com',
  'alkalicore-pa.clients6.google.com',
  'webchannel-alkalimakersuite-pa.clients6.google.com',
  'appsgenaiserver-pa.clients6.google.com',
  'appsgenaiserver-pa.clients.google.com',
  'appsgenaiserver-pa.googleapis.com',
  'notebooklm-pa.googleapis.com',
  'notebooklm.googleapis.com',
  'labstailwind.pa.googleapis.com',
  'aisandbox-pa.googleapis.com',
  'stitch.withgoogle.com',
];

const appleAiSuffixes = [
  'guzzoni.apple.com',
  'smoot.apple.com',
  'apple-relay.apple.com',
  'apple-relay.cloudflare.com',
  'apple-relay.fastly-edge.com',
  'apple-relay.akamaized.net',
  'apple-relay.mask.apple-dns.net',
  'issuer.apple.com',
  'ropes.apple.com',
  'app.apple.com',
  'gateway.icloud.com',
  'gdmf.apple.com',
  'gdmf-ados.apple.com',
  'mesu.apple.com',
];

const appleAiExactDomains = [
  'guzzoni-apple-com.v.aaplimg.com',
  'cp4.cloudflare.com',
  'cp10.cloudflare.com',
  'apple-carry-relay.cloudflare.com',
  'mask.icloud.com',
  'mask-h2.icloud.com',
  'mask-api.icloud.com',
  'mask.apple-dns.net',
  'mask-t.apple-dns.net',
  'mask-api.fe.apple-dns.net',
  'mask-api.fe2.apple-dns.net',
  'gspe1-ssl.ls.apple.com',
  'aapps.mzstatic.com',
];

const metaExtraSuffixes = [
  'muse.ai',
  'metaaivm.com',
  'metaaiusercontent.com',
  'multimango.com',
  'llama.com',
  'atmeta.com',
  'meta.ai',
  'threads.net',
  'threads.com',
];

const claudeQuicBlockRule =
  'AND,((NETWORK,UDP),(DST-PORT,443),(OR,((DOMAIN-SUFFIX,anthropic.com),(DOMAIN-SUFFIX,claude.ai),(DOMAIN-SUFFIX,claude.com),(DOMAIN-SUFFIX,clau.de),(DOMAIN-SUFFIX,claude.app),(DOMAIN-SUFFIX,claudeusercontent.com),(DOMAIN-SUFFIX,claudemcpclient.com),(DOMAIN-SUFFIX,claudemcpcontent.com),(DOMAIN-SUFFIX,modelcontextprotocol.io),(DOMAIN,challenges.cloudflare.com),(DOMAIN-SUFFIX,hcaptcha.com),(DOMAIN-SUFFIX,stripe.com),(DOMAIN-SUFFIX,stripe.network),(DOMAIN-SUFFIX,stripecdn.com),(DOMAIN-SUFFIX,withpersona.com),(DOMAIN-SUFFIX,sift.com),(DOMAIN-SUFFIX,siftscience.com),(IP-CIDR,160.79.104.0/21,no-resolve),(IP-CIDR,153.61.224.0/22,no-resolve),(IP-CIDR,153.61.208.0/20,no-resolve)))),REJECT';

const serviceConfigs = [
  ...baseGroups,
  {
    name: 'Claude',
    baseOption: selectBaseOption,
    earlyStage: true,
    defaultSelected: nonHkRegionPriority,
    icon: `${iconBaseUrl}common/Claude.svg`,
    providers: {
      anthropic: domainProvider('anthropic'),
    },
    // 在 ChatGPT 之前执行：拦截 Anthropic IPv6、拦截 Claude/支付/人机验证 QUIC、确保 Claude 桌面端 Datadog 上报归还 Claude 组
    preRules: [
      'IP-CIDR6,2607:6bc0::/32,REJECT,no-resolve',
      claudeQuicBlockRule,
      'AND,((DOMAIN-SUFFIX,browser-intake-datadoghq.com),(OR,((PROCESS-PATH-REGEX,^/Applications/Claude\\.app/),(PROCESS-NAME,Claude),(PROCESS-NAME,claude)))),Claude',
    ],
    rules: [
      ...claudeCoreSuffixes.map((d) => `DOMAIN-SUFFIX,${d},Claude`),
      ...claudeExactDomains.map((d) => `DOMAIN,${d},Claude`),
      ...claudeSupportSuffixes.map((d) => `DOMAIN-SUFFIX,${d},Claude`),
      'RULE-SET,anthropic,Claude',
      'DOMAIN-KEYWORD,anthropic,Claude',
      'DOMAIN-KEYWORD,claude,Claude',
    ],
    processRules: [
      'PROCESS-PATH-REGEX,^/Applications/Claude\\.app/,Claude',
      'PROCESS-NAME,Claude,Claude',
      'PROCESS-NAME,claude,Claude',
    ],
    ipRules: [
      'IP-CIDR,160.79.104.0/21,Claude,no-resolve',
      'IP-CIDR,153.61.224.0/22,Claude,no-resolve',
      'IP-CIDR,153.61.208.0/20,Claude,no-resolve',
    ],
    dnsServers: (group) => [`https://8.8.8.8/dns-query#${group}`, `tcp://8.8.8.8#${group}`],
    dnsDomains: [
      ...claudeCoreSuffixes.map((d) => `+.${d}`),
      ...claudeSupportSuffixes.map((d) => `+.${d}`),
      ...claudeExactDomains.filter((d) => d !== 'maps.googleapis.com'),
    ],
  },
  {
    name: 'ChatGPT',
    baseOption: selectBaseOption,
    earlyStage: true,
    defaultSelected: nonHkRegionPriority,
    icon: `${iconBaseUrl}common/ChatGPT.svg`,
    providers: {
      openai: domainProvider('openai'),
      openai_ip: ipProvider('openai', 'openai_ip'),
    },
    rules: [
      ...chatgptSuffixes.map((d) => `DOMAIN-SUFFIX,${d},ChatGPT`),
      ...chatgptExactDomains.map((d) => `DOMAIN,${d},ChatGPT`),
      'RULE-SET,openai,ChatGPT',
    ],
    processRules: [
      'PROCESS-PATH-REGEX,^/Applications/ChatGPT\\.app/,ChatGPT',
      'PROCESS-NAME,ChatGPT,ChatGPT',
      'PROCESS-NAME,codex,ChatGPT',
    ],
    ipRules: ['RULE-SET,openai_ip,ChatGPT,no-resolve'],
    dnsServers: (group) => [`https://1.1.1.1/dns-query#${group}`, `tcp://1.1.1.1#${group}`],
    dnsDomains: [
      ...chatgptSuffixes.map((d) => `+.${d}`),
      ...chatgptExactDomains,
    ],
  },
  {
    name: 'Gemini',
    baseOption: selectBaseOption,
    defaultSelected: nonHkRegionPriority,
    icon: `${iconBaseUrl}common/Gemini.svg`,
    providers: {
      google_gemini: domainProvider('google-gemini', 'google-gemini'),
      xai: domainProvider('xai'),
      ai: domainProvider('category-ai-!cn', 'ai'),
    },
    rules: [
      ...geminiSuffixes.map((d) => `DOMAIN-SUFFIX,${d},Gemini`),
      ...geminiExactDomains.map((d) => `DOMAIN,${d},Gemini`),
      'RULE-SET,google_gemini,Gemini',
      'RULE-SET,xai,Gemini',
      'RULE-SET,ai,Gemini',
    ],
    processRules: [
      'PROCESS-PATH-REGEX,^/Applications/Antigravity\\.app/,Gemini',
      'PROCESS-PATH-REGEX,^/Applications/Gemini\\.app/,Gemini',
      'PROCESS-PATH-REGEX,^/Applications/Grok Bot\\.app/,Gemini',
      'PROCESS-NAME,Antigravity,Gemini',
      'PROCESS-NAME,Gemini,Gemini',
      'PROCESS-NAME,language_server,Gemini',
      'PROCESS-NAME,antigravity,Gemini',
      'PROCESS-NAME,agy,Gemini',
    ],
    dnsServers: (group) => [`https://8.8.8.8/dns-query#${group}`, `tcp://8.8.8.8#${group}`],
    dnsDomains: [
      ...geminiSuffixes.map((d) => `+.${d}`),
      ...geminiExactDomains,
    ],
  },
  {
    name: 'Apple AI',
    baseOption: selectBaseOption,
    defaultSelected: nonHkRegionPriority,
    icon: `${iconBaseUrl}common/Apple.svg`,
    rules: [
      ...appleAiSuffixes.map((d) => `DOMAIN-SUFFIX,${d},Apple AI`),
      ...appleAiExactDomains.map((d) => `DOMAIN,${d},Apple AI`),
    ],
    processRules: ['PROCESS-NAME,searchtoold,Apple AI'],
    dnsServers: (group) => [`https://1.0.0.1/dns-query#${group}`, `tcp://1.0.0.1#${group}`],
    dnsDomains: [
      ...appleAiSuffixes.map((d) => `+.${d}`),
      ...appleAiExactDomains,
    ],
  },
  {
    name: 'PayPal',
    baseOption: selectBaseOption,
    earlyStage: true,
    defaultSelected: nonHkRegionPriority,
    icon: `${iconBaseUrl}common/PayPal.svg`,
    providers: {
      paypal: domainProvider('paypal'),
    },
    rules: [
      'DOMAIN-SUFFIX,braintree-api.com,PayPal',
      'DOMAIN-SUFFIX,hyperwallet.com,PayPal',
      'RULE-SET,paypal,PayPal',
    ],
  },
  {
    name: 'Bybit',
    baseOption: selectBaseOption,
    earlyStage: true,
    defaultSelected: bybitRegionPriority,
    icon: `${iconBaseUrl}common/Bybit.svg`,
    providers: {
      bybit: domainProvider('bybit'),
    },
    rules: [
      'DOMAIN-KEYWORD,bybit,Bybit',
      'DOMAIN-SUFFIX,bytick.com,Bybit',
      'DOMAIN-SUFFIX,bycsi.com,Bybit',
      'RULE-SET,bybit,Bybit',
    ],
  },
  {
    name: 'Google',
    baseOption: selectBaseOption,
    defaultSelected: nonHkRegionPriority,
    icon: `${iconBaseUrl}common/Google.svg`,
    providers: {
      google: domainProvider('google'),
      google_ip: ipProvider('google', 'google_ip'),
    },
    rules: [
      'DOMAIN-SUFFIX,telephony.goog,Google',
      'DOMAIN-SUFFIX,lens.l.google.com,Google',
      'RULE-SET,google,Google',
    ],
    ipRules: ['RULE-SET,google_ip,Google,no-resolve'],
  },
  {
    name: 'GitHub',
    baseOption: selectBaseOption,
    icon: `${iconBaseUrl}common/GitHub.svg`,
    providers: {
      github: domainProvider('github'),
    },
    rules: [
      'DOMAIN-SUFFIX,github.com,GitHub',
      'DOMAIN-SUFFIX,githubusercontent.com,GitHub',
      'RULE-SET,github,GitHub',
    ],
  },
  {
    name: 'Telegram',
    baseOption: selectBaseOption,
    icon: `${iconBaseUrl}common/Telegram.svg`,
    providers: {
      telegram: domainProvider('telegram'),
      telegram_ip: ipProvider('telegram', 'telegram_ip'),
    },
    rules: ['RULE-SET,telegram,Telegram'],
    ipRules: ['RULE-SET,telegram_ip,Telegram,no-resolve'],
  },
  {
    name: 'Twitter',
    baseOption: selectBaseOption,
    defaultSelected: nonHkRegionPriority,
    icon: `${iconBaseUrl}common/Twitter.svg`,
    providers: {
      twitter: domainProvider('twitter'),
      twitter_ip: ipProvider('twitter', 'twitter_ip'),
    },
    rules: ['RULE-SET,twitter,Twitter'],
    ipRules: ['RULE-SET,twitter_ip,Twitter,no-resolve'],
  },
  {
    name: 'Meta',
    baseOption: selectBaseOption,
    defaultSelected: nonHkRegionPriority,
    icon: `${iconBaseUrl}common/Meta.svg`,
    providers: {
      meta: domainProvider('meta'),
      facebook_ip: ipProvider('facebook', 'facebook_ip'),
    },
    rules: [
      ...metaExtraSuffixes.map((d) => `DOMAIN-SUFFIX,${d},Meta`),
      'DOMAIN-KEYWORD,whatsapp,Meta',
      'RULE-SET,meta,Meta',
    ],
    processRules: [
      'PROCESS-PATH-REGEX,^/Applications/Muse\\.app/,Meta',
      'PROCESS-NAME,Muse,Meta',
    ],
    ipRules: ['RULE-SET,facebook_ip,Meta,no-resolve'],
    dnsServers: (group) => [`https://8.8.8.8/dns-query#${group}`, `tcp://8.8.8.8#${group}`],
    dnsDomains: [
      ...metaExtraSuffixes.map((d) => `+.${d}`),
      '+.meta.com',
      '+.facebook.com',
      '+.fbcdn.net',
      '+.cdninstagram.com',
    ],
  },
  {
    name: 'TikTok',
    baseOption: selectBaseOption,
    defaultSelected: nonHkRegionPriority,
    icon: `${iconBaseUrl}common/TikTok.svg`,
    providers: {
      tiktok: domainProvider('tiktok'),
      tiktok_ip: ipProvider('tiktok', 'tiktok_ip'),
    },
    rules: [
      'DOMAIN-SUFFIX,ttwstatic.com,TikTok',
      'DOMAIN-SUFFIX,bytefcdn-oversea.com,TikTok',
      'DOMAIN-SUFFIX,bytefcdn-ttpeu.com,TikTok',
      'DOMAIN-SUFFIX,byteicdn.com,TikTok',
      'DOMAIN-SUFFIX,ttlivecdn.com,TikTok',
      'DOMAIN-SUFFIX,ttoverseaus.net,TikTok',
      'DOMAIN-SUFFIX,sgsnssdk.com,TikTok',
      'RULE-SET,tiktok,TikTok',
    ],
    ipRules: ['RULE-SET,tiktok_ip,TikTok,no-resolve'],
  },
  {
    name: 'YouTube',
    baseOption: selectBaseOption,
    icon: `${iconBaseUrl}common/YouTube.svg`,
    providers: {
      youtube: domainProvider('youtube'),
    },
    rules: ['RULE-SET,youtube,YouTube'],
  },
  {
    name: '国外流媒体',
    baseOption: selectBaseOption,
    icon: `${iconBaseUrl}common/ForeignMedia.svg`,
    providers: {
      netflix: domainProvider('netflix'),
      netflix_ip: ipProvider('netflix', 'netflix_ip'),
      disney: domainProvider('disney'),
      primevideo: domainProvider('primevideo'),
      hulu: domainProvider('hulu'),
      hbo: domainProvider('hbo'),
      spotify: domainProvider('spotify'),
      spotify_ip: ipProvider('spotify', 'spotify_ip'),
      tidal: domainProvider('tidal'),
    },
    rules: [
      'RULE-SET,netflix,国外流媒体',
      'RULE-SET,disney,国外流媒体',
      'RULE-SET,primevideo,国外流媒体',
      'RULE-SET,hulu,国外流媒体',
      'RULE-SET,hbo,国外流媒体',
      'RULE-SET,spotify,国外流媒体',
      'RULE-SET,tidal,国外流媒体',
    ],
    ipRules: [
      'RULE-SET,netflix_ip,国外流媒体,no-resolve',
      'RULE-SET,spotify_ip,国外流媒体,no-resolve',
    ],
  },
  {
    name: '哔哩哔哩',
    baseOption: selectBaseOption,
    direct: true,
    defaultSelected: '直连',
    icon: `${iconBaseUrl}common/Bilibili.svg`,
    providers: {
      bilibili: domainProvider('bilibili'),
      bilibili_ip: ipProvider('bilibili', 'bilibili_ip'),
    },
    rules: ['RULE-SET,bilibili,哔哩哔哩'],
    ipRules: ['RULE-SET,bilibili_ip,哔哩哔哩,no-resolve'],
  },
  {
    name: '小红书',
    baseOption: selectBaseOption,
    direct: true,
    defaultSelected: '直连',
    icon: `${iconBaseUrl}common/Xiaohongshu.svg`,
    providers: {
      xiaohongshu: domainProvider('xiaohongshu'),
    },
    rules: [
      'DOMAIN,lng.xiaohongshu.com,小红书',
      'DOMAIN-SUFFIX,xhslink.com,小红书',
      'DOMAIN-SUFFIX,xhs.cn,小红书',
      'DOMAIN-SUFFIX,xiaohongshu.com.cn,小红书',
      'DOMAIN-SUFFIX,rednote.com,小红书',
      'RULE-SET,xiaohongshu,小红书',
    ],
  },
  {
    name: '抖音',
    baseOption: selectBaseOption,
    direct: true,
    defaultSelected: '直连',
    icon: `${iconBaseUrl}common/Douyin.svg`,
    providers: {
      douyin: baseRuleProviders.douyin,
    },
    rules: [
      'DOMAIN-SUFFIX,douyin.com,抖音',
      'RULE-SET,douyin,抖音',
    ],
  },
  {
    name: '游戏',
    baseOption: selectBaseOption,
    direct: true,
    defaultSelected: '直连',
    icon: `${iconBaseUrl}common/Xbox.svg`,
    providers: {
      supercell: domainProvider('supercell'),
      roblox: domainProvider('roblox'),
      riot: domainProvider('riot'),
      steam: domainProvider('steam'),
      steam_ip: ipProvider('steam', 'steam_ip'),
      category_games: domainProvider('category-games', 'category-games'),
    },
    rules: [
      // 国内游戏下载 CDN 强制直连省流量（置于游戏大组前）
      'RULE-SET,games_download_cn,直连',
      // 三角洲行动国际服 & 腾讯海外 Level Infinite 发行底座
      'DOMAIN-SUFFIX,playdeltaforce.com,游戏',
      'DOMAIN-SUFFIX,dgameglobal.com,游戏',
      'DOMAIN-SUFFIX,levelinfinite.com,游戏',
      'DOMAIN-SUFFIX,intlgame.com,游戏',
      'DOMAIN-SUFFIX,playerinfinite.com,游戏',
      'DOMAIN-SUFFIX,proximabeta.com,游戏',
      'DOMAIN-SUFFIX,iegglobal.com,游戏',
      'DOMAIN-SUFFIX,iegcom.com,游戏',
      'DOMAIN-SUFFIX,gcloudsdk.com,游戏',
      'DOMAIN-SUFFIX,amsoveasea.com,游戏',
      'DOMAIN-SUFFIX,centauriglobal.com,游戏',
      'DOMAIN-SUFFIX,anticheatexpert.com,游戏',
      // Supercell / Roblox / Riot / Steam / 综合大厂游戏库
      'DOMAIN-SUFFIX,supercell.com,游戏',
      'DOMAIN-SUFFIX,supercellid.com,游戏',
      'DOMAIN-SUFFIX,clashroyale.com,游戏',
      'DOMAIN-SUFFIX,clashofclans.com,游戏',
      'RULE-SET,supercell,游戏',
      'RULE-SET,roblox,游戏',
      'RULE-SET,riot,游戏',
      'RULE-SET,steam,游戏',
      'RULE-SET,category_games,游戏',
    ],
    ipRules: ['RULE-SET,steam_ip,游戏,no-resolve'],
  },
  {
    name: 'Apple',
    baseOption: selectBaseOption,
    direct: true,
    defaultSelected: '直连',
    icon: `${iconBaseUrl}common/Apple.svg`,
    providers: {
      apple: domainProvider('apple'),
      apple_ip: ipProvider('apple', 'apple_ip'),
    },
    rules: [
      'DOMAIN,lcdn-registration.apple.com,Apple',
      'DOMAIN,lcdn-locator.apple.com,Apple',
      'DOMAIN-SUFFIX,push.apple.com,Apple',
      'DOMAIN-SUFFIX,swcdn.apple.com,Apple',
      'DOMAIN-SUFFIX,swdist.apple.com,Apple',
      'DOMAIN-SUFFIX,swdownload.apple.com,Apple',
      'DOMAIN-SUFFIX,appldnld.apple.com,Apple',
      'DOMAIN-SUFFIX,oscdn.apple.com,Apple',
      'DOMAIN-SUFFIX,updates-http.cdn-apple.com,Apple',
      'DOMAIN-SUFFIX,updates.cdn-apple.com,Apple',
      'DOMAIN,iosapps.itunes.apple.com,Apple',
      'DOMAIN,osxapps.itunes.apple.com,Apple',
      'DOMAIN-SUFFIX,xp.apple.com,Apple',
      'DOMAIN-SUFFIX,swscan.apple.com,Apple',
      'DOMAIN-SUFFIX,configuration.apple.com,Apple',
      'PROCESS-NAME,softwareupdated,Apple',
      'PROCESS-NAME,softwareupdate_download_service,Apple',
      'PROCESS-NAME,softwareupdate_notify_agent,Apple',
      'PROCESS-NAME,cloudd,Apple',
      'PROCESS-NAME,photolibraryd,Apple',
      'PROCESS-NAME,Photos,Apple',
      'PROCESS-NAME,cloudphotod,Apple',
      'RULE-SET,apple,Apple',
    ],
    ipRules: ['RULE-SET,apple_ip,Apple,no-resolve'],
  },
  {
    name: 'Speedtest',
    baseOption: selectBaseOption,
    direct: true,
    defaultSelected: '直连',
    icon: `${iconBaseUrl}common/Speedtest.svg`,
    providers: {
      speedtest: domainProvider('speedtest'),
    },
    rules: [
      'PROCESS-PATH-REGEX,^/Applications/Speedtest\\.app/,Speedtest',
      'PROCESS-NAME,Speedtest,Speedtest',
      'RULE-SET,speedtest,Speedtest',
    ],
  },
  {
    name: 'FCM',
    baseOption: selectBaseOption,
    direct: true,
    defaultSelected: '直连',
    icon: `${iconBaseUrl}common/FCM.svg`,
    providers: {
      googlefcm: domainProvider('googlefcm'),
    },
    rules: ['RULE-SET,googlefcm,FCM'],
  },
  {
    name: 'Microsoft',
    baseOption: selectBaseOption,
    direct: true,
    defaultSelected: '直连',
    icon: `${iconBaseUrl}common/Microsoft.svg`,
    providers: {
      microsoft: domainProvider('microsoft'),
      microsoft_ip: ipProvider('microsoft', 'microsoft_ip'),
    },
    rules: ['RULE-SET,microsoft,Microsoft'],
    ipRules: ['RULE-SET,microsoft_ip,Microsoft,no-resolve'],
  },
  {
    name: 'Crypto',
    baseOption: selectBaseOption,
    defaultSelected: bybitRegionPriority,
    icon: `${iconBaseUrl}common/Bitcoin.svg`,
    providers: {
      cryptocurrency: domainProvider('category-cryptocurrency', 'cryptocurrency'),
    },
    rules: ['RULE-SET,cryptocurrency,Crypto'],
  },
  {
    name: 'AdBlock',
    baseOption: selectBaseOption,
    reject: true,
    priority: true,
    icon: `${iconBaseUrl}common/AdBlock.svg`,
    providers: {
      'category-ads': domainProvider('category-ads'),
    },
    rules: ['RULE-SET,category-ads,AdBlock'],
  },
];

/**
 * 适配 Bettbox / DuiduiCloud 策略组开关
 * 声明哪些开关属于策略组：基础策略组 + 全部分流策略组。
 */
Compatible_With_Bettbox.policyGroupOptions = serviceConfigs.map((svc) => svc.name);

const customRoutes = typeof bettboxRoutes !== 'undefined' && Array.isArray(bettboxRoutes) ? bettboxRoutes : [];
const groupOrder = typeof bettboxOrder !== 'undefined' && Array.isArray(bettboxOrder) ? bettboxOrder : [];

const builtinRuleDeps = [
  ['PayPal', 'Claude'],
  ['Bybit', 'Claude'],
  ['Bybit', 'Crypto'],
  ['ChatGPT', 'Claude'],
  ['Claude', 'Gemini'],
  ['ChatGPT', 'Gemini'],
  ['Apple AI', 'Gemini'],
  ['Meta', 'Gemini'],
  ['Gemini', 'Google'],
  ['Gemini', 'Twitter'],
  ['Gemini', 'Microsoft'],
  ['Apple AI', 'Apple'],
  ['YouTube', 'Google'],
  ['FCM', 'Google'],
  ['GitHub', 'Microsoft'],
  ['哔哩哔哩', '国外流媒体'],
];

const customRuleDeps =
  typeof bettboxRuleDeps !== 'undefined' && Array.isArray(bettboxRuleDeps) ? bettboxRuleDeps : [];
const allRuleDeps = [...builtinRuleDeps, ...customRuleDeps];

const builtInReservedNames = [
  'GLOBAL',
  'DIRECT',
  'REJECT',
  'REJECT-DROP',
  'PASS',
  'PASS-RULE',
  'COMPATIBLE',
  '默认代理',
  '直连',
  '其他节点',
  '其他节点-自动选择',
  ...serviceConfigs.map((svc) => svc.name),
  ...allRegionDefinitions.flatMap((region) => [region.name, `${region.name}-自动选择`]),
  ...directProxies.map((p) => p.name),
];

const invisibleCharsRegex =
  /[\p{Default_Ignorable_Code_Point}--[\u200C\u200D\uFE00-\uFE0F\u{E0020}-\u{E007F}\u{E0100}-\u{E01EF}]]/gv;

function toMatchableName(name) {
  return typeof name === 'string' ? name.replace(invisibleCharsRegex, '') : name;
}

const regionMatchCache = new Map();
function getMatchedRegions(proxyName) {
  if (regionMatchCache.has(proxyName)) {
    return regionMatchCache.get(proxyName);
  }

  const matchableName = toMatchableName(proxyName);
  const regions = allRegionDefinitions.filter((region) => region.regex.test(matchableName));
  regionMatchCache.set(proxyName, regions);

  return regions;
}

const userNodeNames =
  typeof bettboxNodeNames !== 'undefined' && Array.isArray(bettboxNodeNames)
    ? bettboxNodeNames.filter((name) => typeof name === 'string' && name)
    : [];

Compatible_With_Bettbox.nodeRegions = Object.fromEntries(
  userNodeNames.map((name) => [
    name,
    getMatchedRegions(name)
      .filter((region) => activeRegionDefinitions.includes(region))
      .map((region) => region.name),
  ]),
);

const flagRegex = /\p{RGI_Emoji_Flag_Sequence}/v;
function normalizeProxyName(proxy) {
  const originalName = proxy.name;
  const flag = originalName.match(flagRegex)?.[0];
  const nameWithoutFlag = (flag ? originalName.replace(flag, '') : originalName).replace(/\s+/g, ' ').trim();
  const matchedRegions = getMatchedRegions(originalName);
  const regionFlag = flag || matchedRegions.find((region) => region.flag)?.flag;
  const normalizedName = regionFlag
    ? (nameWithoutFlag ? `${regionFlag} ${nameWithoutFlag}` : regionFlag)
    : nameWithoutFlag;

  if (normalizedName !== originalName) {
    regionMatchCache.set(normalizedName, matchedRegions);
  }

  return normalizedName === originalName ? proxy : { ...proxy, name: normalizedName };
}

function resolveDialerTarget(target, renameMap, proxyNames, groupMembers) {
  const seen = new Set();
  let current = target;
  while (!seen.has(current)) {
    seen.add(current);
    if (renameMap.has(current)) return renameMap.get(current);
    if (proxyNames.has(current)) return current;
    const members = groupMembers.get(current);
    if (members?.length !== 1) return null;
    current = members[0];
  }
  return null;
}

function fixDialerProxy(proxy, renameMap, proxyNames, groupMembers) {
  if (proxy['dialer-proxy'] == null || proxy['dialer-proxy'] === '') return proxy;
  const target = resolveDialerTarget(String(proxy['dialer-proxy']), renameMap, proxyNames, groupMembers);
  if (target === null) return null;
  return target === proxy['dialer-proxy'] ? proxy : { ...proxy, 'dialer-proxy': target };
}

function filterAndNormalizeProxies(config) {
  regionMatchCache.clear();

  const filterLowRateProxiesEnabled = ruleOptionsEnable.过滤低倍率节点;
  const filterHighRateProxiesEnabled = ruleOptionsEnable.过滤高倍率节点;
  const filterNonRegionProxiesEnabled = ruleOptionsEnable.过滤非地区节点;

  const lowRateRegex = filterLowRateProxiesEnabled
    ? rateRegionDefinitions.find((r) => r.name === lowRateRegionName)?.regex
    : null;
  const highRateRegex = filterHighRateProxiesEnabled
    ? rateRegionDefinitions.find((r) => r.name === highRateRegionName)?.regex
    : null;

  const originalProxies = (Array.isArray(config.proxies) ? config.proxies : [])
    .filter((proxy) => proxy && typeof proxy === 'object' && proxy.name != null)
    .map((proxy) => (typeof proxy.name === 'string' ? proxy : { ...proxy, name: String(proxy.name) }));

  const filteredRawProxies = originalProxies.filter((proxy) => {
    const type = String(proxy.type ?? '').toLowerCase();
    if (type === 'direct' || type === 'reject' || type === 'rematch') return false;

    const matchableName = toMatchableName(proxy.name);

    if (lowRateRegex?.test(matchableName) || highRateRegex?.test(matchableName)) return false;

    if (!filterNonRegionProxiesEnabled) return true;

    const isRegionProxy = getMatchedRegions(proxy.name).some((region) => activeRegionDefinitions.includes(region));

    return isRegionProxy || !excludeFilter.test(matchableName);
  });

  const reservedProxyNames = new Set([
    ...builtInReservedNames,
    ...customRoutes
      .filter((route) => route && typeof route.name === 'string' && Array.isArray(route.sets) && route.sets.length > 0)
      .map((route) => route.name),
  ]);
  const renameMap = new Map();
  const normalizedProxies = [];
  const rawNames = new Set();
  const proxyNames = new Set();

  for (const rawProxy of filteredRawProxies) {
    if (rawNames.has(rawProxy.name)) continue;
    rawNames.add(rawProxy.name);

    let normalized = normalizeProxyName(rawProxy);
    const baseName = normalized.name || '节点';
    let candidate = baseName;
    if (proxyNames.has(candidate) || reservedProxyNames.has(candidate)) {
      let index = 2;
      while (proxyNames.has(`${baseName} ${index}`) || reservedProxyNames.has(`${baseName} ${index}`)) index++;
      candidate = `${baseName} ${index}`;
    }
    if (candidate !== normalized.name) {
      regionMatchCache.set(candidate, getMatchedRegions(rawProxy.name));
      normalized = { ...normalized, name: candidate };
    }
    if (normalized.name !== rawProxy.name) {
      renameMap.set(rawProxy.name, normalized.name);
    }
    proxyNames.add(normalized.name);
    normalizedProxies.push(normalized);
  }

  const groupMembers = new Map(
    (Array.isArray(config['proxy-groups']) ? config['proxy-groups'] : [])
      .filter((group) => group && group.name != null && Array.isArray(group.proxies))
      .map((group) => [String(group.name), group.proxies.map(String)]),
  );
  let filteredProxies = normalizedProxies
    .map((proxy) => fixDialerProxy(proxy, renameMap, proxyNames, groupMembers))
    .filter(Boolean);
  for (; ;) {
    const names = new Set(filteredProxies.map((proxy) => proxy.name));
    const next = filteredProxies.filter((proxy) => !proxy['dialer-proxy'] || names.has(proxy['dialer-proxy']));
    if (next.length === filteredProxies.length) break;
    filteredProxies = next;
  }

  if (!filteredProxies.length) {
    throw new Error('配置文件中未找到任何代理节点');
  }

  const preferIpv6 = ruleOptionsEnable.优先连接IPv6节点;
  return filteredProxies.map((proxy) => {
    const type = String(proxy.type ?? '').toLowerCase();
    const needsUdp =
      proxy.udp == null &&
      ((udpOptionalProxyTypes.has(type) &&
        !(type === 'masque' && String(proxy.network ?? '').toLowerCase() === 'h3-l4proxy')) ||
        (type === 'snell' && Number(proxy.version) >= 3));
    const needsIpv6 = preferIpv6 && proxy['ip-version'] !== 'ipv6-prefer';
    if (!needsUdp && !needsIpv6) return proxy;
    return {
      ...proxy,
      ...(needsUdp && { udp: true }),
      ...(needsIpv6 && { 'ip-version': 'ipv6-prefer' }),
    };
  });
}

function prioritizeResidentialNodes(names) {
  return names
    .map((name, index) => ({
      name,
      index,
      residential: residentialNodeRegex.test(toMatchableName(name)) ? 0 : 1,
    }))
    .sort((a, b) => a.residential - b.residential || a.index - b.index)
    .map((item) => item.name);
}

function createRegionGroup(name, icon, proxies, userNodes) {
  const generateRegionAutoSelectEnabled = ruleOptionsEnable.生成地区自动选择组 || ruleOptionsEnable.隐藏地区手动选择组;
  const hideManualSelectGroupEnabled = ruleOptionsEnable.隐藏地区手动选择组;
  const region = userNodes ? { 'x-region': name } : {};
  const regionNodes = userNodes?.length ? { 'x-region-nodes': userNodes } : {};

  if (generateRegionAutoSelectEnabled) {
    const urlTestName = `${name}-自动选择`;
    return [
      {
        ...urlTestBaseOption,
        name: urlTestName,
        ...region,
        proxies,
      },
      {
        ...selectBaseOption,
        name,
        icon,
        ...region,
        ...regionNodes,
        proxies: [urlTestName, ...proxies],
        hidden: hideManualSelectGroupEnabled,
      },
    ];
  }
  return [
    {
      ...selectBaseOption,
      name,
      icon,
      ...region,
      ...regionNodes,
      proxies,
      hidden: hideManualSelectGroupEnabled,
    },
  ];
}

function buildRegionGroups(filteredProxies) {
  const generateRateGroupEnabled = ruleOptionsEnable.生成高低倍率组;

  const regionGroups = Object.fromEntries(allRegionDefinitions.map(({ name }) => [name, []]));
  const otherProxies = [];

  for (const proxy of filteredProxies) {
    const matchedRegions = getMatchedRegions(proxy.name);
    const isRegionProxy = matchedRegions.some((region) => activeRegionDefinitions.includes(region));

    for (const region of matchedRegions) {
      regionGroups[region.name].push(proxy.name);
    }

    if (!isRegionProxy) {
      otherProxies.push(proxy.name);
    }
  }

  for (const name of Object.keys(regionGroups)) {
    if (regionGroups[name].length > 1) {
      regionGroups[name] = prioritizeResidentialNodes(regionGroups[name]);
    }
  }

  const regionDefs = [
    ...allRegionDefinitions.filter(
      (r) => regionGroups[r.name].length > 0 && (generateRateGroupEnabled || !rateRegionDefinitions.includes(r)),
    ),
    ...(otherProxies.length > 0
      ? [{ name: '其他节点', icon: `${iconBaseUrl}common/WorldMap.svg`, other: true }]
      : []),
  ];

  return sortByGroupOrder(regionDefs).flatMap((r) =>
    r.other
      ? createRegionGroup(r.name, r.icon, prioritizeResidentialNodes(otherProxies))
      : createRegionGroup(
        r.name,
        r.icon,
        regionGroups[r.name],
        activeRegionDefinitions.includes(r)
          ? userNodeNames.filter((name) => Compatible_With_Bettbox.nodeRegions[name].includes(r.name))
          : undefined,
      ),
  );
}

function buildCustomServices(reservedNames) {
  const knownProviders = { ...baseRuleProviders };
  for (const svc of serviceConfigs) Object.assign(knownProviders, svc.providers || {});
  const providerByUrl = new Map(Object.entries(knownProviders).map(([name, provider]) => [provider.url, name]));
  const services = [];

  for (const route of customRoutes) {
    if (!route || typeof route.name !== 'string' || reservedNames.has(route.name) || !Array.isArray(route.sets)) continue;

    const providers = {};
    const rules = [];
    const ipRules = [];
    for (const set of route.sets) {
      if (!set || typeof set.tag !== 'string') continue;

      const ipcidr = set.type === 'geoip';
      const kind = ipcidr ? 'geoip' : 'geosite';
      const bundled = typeof set.url !== 'string';
      const url = bundled ? `${ruleSetBaseUrl}${kind}/${set.tag}.mrs` : set.url;
      const format = !bundled && ['yaml', 'text'].includes(set.format) ? set.format : 'mrs';
      const ext = format === 'text' ? 'list' : format;
      let providerName = providerByUrl.get(url);
      if (!providerName) {
        providerName = ipcidr ? `${set.tag}_ip` : set.tag;
        while (knownProviders[providerName]) providerName = `${providerName}_`;
        knownProviders[providerName] = {
          ...(ipcidr ? ruleProviderCommonIpcidr : ruleProviderCommonDomain),
          url,
          format,
          path: `./ruleset/${kind}/${set.tag}.${ext}`,
          ...(bundled && { 'path-in-bundle': `geo/${kind}/${set.tag}.mrs` }),
        };
        providerByUrl.set(url, providerName);
      }
      providers[providerName] = knownProviders[providerName];
      (ipcidr ? ipRules : rules).push(
        ipcidr ? `RULE-SET,${providerName},${route.name},no-resolve` : `RULE-SET,${providerName},${route.name}`,
      );
    }
    if (!rules.length && !ipRules.length) continue;

    reservedNames.add(route.name);
    const reject = route.target === 'REJECT';
    services.push({
      name: route.name,
      baseOption: selectBaseOption,
      custom: true,
      direct: true,
      reject,
      ...(!reject && typeof route.target === 'string' && { defaultSelected: route.target }),
      ...(typeof route.icon === 'string' && route.icon && { icon: route.icon }),
      providers,
      rules,
      ipRules,
    });
  }

  return services;
}

const groupOrderKeys = (() => {
  if (!groupOrder.length) return null;

  const serviceNames = serviceConfigs.map((svc) => svc.name);
  const anchorIndex = serviceNames.indexOf('AdBlock');
  serviceNames.splice(
    anchorIndex < 0 ? serviceNames.length : anchorIndex,
    0,
    ...customRoutes.map((route) => route?.name).filter((name) => typeof name === 'string'),
  );
  const names = [...serviceNames, ...allRegionDefinitions.map((region) => region.name)];

  const rank = new Map(groupOrder.map((name, index) => [name, index]));
  const keys = new Map();
  let last = -1;
  names.forEach((name, index) => {
    const order = rank.get(name);
    if (order !== undefined) last = order;
    if (typeof name === 'string' && !keys.has(name)) keys.set(name, [order ?? last + 0.5, index]);
  });

  const serviceRanks = serviceNames
    .map((name) => rank.get(name))
    .filter((order) => order !== undefined);
  const directOrder = rank.get('直连');
  const directFallback = serviceRanks.length ? Math.max(...serviceRanks) + 0.75 : -0.25;
  keys.set('直连', [directOrder ?? directFallback, names.length]);

  const otherOrder = rank.get('其他节点');
  keys.set('其他节点', [otherOrder ?? groupOrder.length, names.length + 1]);
  return keys;
})();

function sortByGroupOrder(services) {
  if (!groupOrderKeys) return services;

  const keyOf = (name) =>
    groupOrderKeys.get(name) ?? groupOrderKeys.get(name.replace(/-自动选择$/, '')) ?? [Infinity, Infinity];
  return services
    .map((svc, index) => ({ svc, index, key: keyOf(svc.name) }))
    .sort((a, b) => a.key[0] - b.key[0] || a.key[1] - b.key[1] || a.index - b.index)
    .map((entry) => entry.svc);
}

function sortRuleServices(services) {
  if (services.length <= 1) return services;

  const indexByName = new Map(services.map((svc, index) => [svc.name, index]));
  const adj = Array.from({ length: services.length }, () => new Set());
  const indegree = new Array(services.length).fill(0);

  for (const dep of allRuleDeps) {
    if (!Array.isArray(dep) || dep.length < 2) continue;
    const from = indexByName.get(dep[0]);
    const to = indexByName.get(dep[1]);
    if (from === undefined || to === undefined || from === to || adj[from].has(to)) continue;
    adj[from].add(to);
    indegree[to]++;
  }

  const priority = Array.from({ length: services.length }, (_, index) => index);
  for (let pass = 0; pass < services.length; pass++) {
    let changed = false;
    for (let u = 0; u < services.length; u++) {
      for (const v of adj[u]) {
        if (priority[v] < priority[u]) {
          priority[u] = priority[v];
          changed = true;
        }
      }
    }
    if (!changed) break;
  }

  const placed = new Array(services.length).fill(false);
  const result = [];
  for (let count = 0; count < services.length; count++) {
    let next = -1;
    for (let i = 0; i < services.length; i++) {
      if (!placed[i] && indegree[i] === 0) {
        if (next === -1 || priority[i] < priority[next]) next = i;
      }
    }
    if (next === -1) {
      for (let i = 0; i < services.length; i++) {
        if (!placed[i] && (next === -1 || priority[i] < priority[next])) next = i;
      }
    }
    placed[next] = true;
    result.push(services[next]);
    for (const target of adj[next]) {
      indegree[target]--;
    }
  }
  return result;
}

function buildFunctionalGroups(filteredProxies, generatedRegionGroups) {
  const minimalModeEnabled = ruleOptionsEnable.极简国内外分流模式;
  const addAllNodesToServiceGroupsEnabled = ruleOptionsEnable.分流组添加所有节点;
  const hideManualSelectGroupEnabled = ruleOptionsEnable.隐藏地区手动选择组;

  const functionalGroups = [];
  const earlyRules = [];
  const functionalRules = [];
  const functionalProcessRules = [];
  const functionalIpRules = [];
  const priorityRules = [];
  const dnsPolicyEntries = [];
  const finalRuleProviders = { ...baseRuleProviders };

  const allProxiesNames = filteredProxies.map((p) => p.name);
  const groupNamesOfSelect = generatedRegionGroups.filter((g) => g.type === 'select').map((g) => g.name);
  const baseGroupNames = baseGroups.filter((g) => ruleOptionsEnable[g.name]).map((g) => g.name);

  if (minimalModeEnabled) {
    const autoSelectGroupEnabled = ruleOptionsEnable.自动选择;

    const adBlockService = ruleOptionsEnable.AdBlock ? serviceConfigs.find((svc) => svc.priority) : null;
    const adBlockGroup = adBlockService && {
      ...adBlockService.baseOption,
      name: adBlockService.name,
      icon: adBlockService.icon,
      proxies: [...rejectGroupProxies],
    };
    if (adBlockService) {
      priorityRules.push(...adBlockService.rules);
      Object.assign(finalRuleProviders, adBlockService.providers);
    }

    const defaultGroup = {
      ...selectBaseOption,
      name: '默认代理',
      proxies: [...allProxiesNames, ...(autoSelectGroupEnabled ? ['自动选择'] : [])],
      icon: `${iconBaseUrl}common/Proxy.svg`,
    };

    const autoSelectGroup = {
      ...urlTestBaseOption,
      name: '自动选择',
      proxies: allProxiesNames,
      hidden: true,
    };

    const directGroup = {
      ...selectBaseOption,
      name: '直连',
      url: directTestUrl,
      'default-selected': '🇨🇳 直连 | IPv4优先',
      proxies: directProxies.map((p) => p.name),
      icon: `${iconBaseUrl}flag/China.svg`,
      hidden: true,
    };

    return {
      orderedGroups: [
        defaultGroup,
        ...(autoSelectGroupEnabled ? [autoSelectGroup] : []),
        ...(adBlockGroup ? [adBlockGroup] : []),
        directGroup,
      ],
      earlyRules: [],
      functionalRules: [],
      functionalProcessRules: [],
      functionalIpRules: [],
      priorityRules,
      dnsPolicyEntries: [],
      finalRuleProviders,
      enabledGroupNames: new Set([
        '默认代理',
        '直连',
        ...(autoSelectGroupEnabled ? ['自动选择'] : []),
        ...(adBlockGroup ? ['AdBlock'] : []),
      ]),
    };
  }

  functionalGroups.push({
    ...selectBaseOption,
    name: '默认代理',
    proxies: [...groupNamesOfSelect, ...baseGroupNames],
    icon: `${iconBaseUrl}common/Proxy.svg`,
  });

  const reservedNames = new Set([
    ...builtInReservedNames,
    ...allProxiesNames,
  ]);
  const builtinServices = serviceConfigs.filter((svc) => ruleOptionsEnable[svc.name]);
  const allServices = [...builtinServices];
  const anchorIndex = allServices.findIndex((svc) => svc.name === 'AdBlock');
  allServices.splice(anchorIndex < 0 ? allServices.length : anchorIndex, 0, ...buildCustomServices(reservedNames));
  const orderedServices = sortByGroupOrder(allServices);

  const priorityServices = sortRuleServices(orderedServices.filter((svc) => svc.priority || svc.reject));
  const earlyServices = sortRuleServices(orderedServices.filter((svc) => !svc.priority && !svc.reject && svc.earlyStage));
  const regularServices = sortRuleServices(orderedServices.filter((svc) => !svc.priority && !svc.reject && !svc.earlyStage));

  const collectServiceRules = (svc, targetList) => {
    if (svc.rules?.length) targetList.push(...svc.rules);
    if (svc.processRules?.length) functionalProcessRules.push(...svc.processRules);
    if (svc.ipRules?.length) functionalIpRules.push(...svc.ipRules);
    Object.assign(finalRuleProviders, svc.providers || {});

    if (!svc.reject && !svc.direct) {
      const dnsServers = typeof svc.dnsServers === 'function' ? svc.dnsServers(svc.name) : policyDNS(svc.name);
      if (svc.dnsDomains?.length) {
        for (const domain of svc.dnsDomains) {
          dnsPolicyEntries.push([domain, dnsServers]);
        }
      }
      for (const rule of svc.rules || []) {
        if (!rule.startsWith('RULE-SET,')) continue;
        const provider = rule.split(',')[1];
        if (provider && finalRuleProviders[provider]) {
          dnsPolicyEntries.push([`rule-set:${provider}`, dnsServers]);
        }
      }
    }
  };

  for (const svc of priorityServices) {
    if (svc.preRules?.length) priorityRules.push(...svc.preRules);
    collectServiceRules(svc, priorityRules);
  }
  for (const svc of earlyServices) {
    if (svc.preRules?.length) earlyRules.push(...svc.preRules);
  }
  for (const svc of earlyServices) {
    collectServiceRules(svc, earlyRules);
  }
  for (const svc of regularServices) {
    if (svc.preRules?.length) functionalRules.push(...svc.preRules);
    collectServiceRules(svc, functionalRules);
  }

  for (const svc of orderedServices) {
    let groupProxies = [];
    if (svc.includeAll) {
      groupProxies = [...allProxiesNames];
    } else if (svc.reject) {
      groupProxies = [...rejectGroupProxies];
    } else {
      groupProxies = !addAllNodesToServiceGroupsEnabled
        ? ['默认代理', ...baseGroupNames, ...groupNamesOfSelect, ...(svc.direct ? ['直连'] : [])]
        : [
          '默认代理',
          ...baseGroupNames,
          ...groupNamesOfSelect,
          ...allProxiesNames,
          ...(svc.direct ? ['直连'] : []),
        ];
    }

    const defaultCandidates = Array.isArray(svc.defaultSelected)
      ? svc.defaultSelected
      : svc.defaultSelected !== undefined
        ? [svc.defaultSelected]
        : [];
    const selected = defaultCandidates.find((name) => groupProxies.includes(name));
    functionalGroups.push({
      ...svc.baseOption,
      name: svc.name,
      ...(svc.icon && { icon: svc.icon }),
      proxies: groupProxies,
      ...(selected !== undefined && { 'default-selected': selected }),
    });
  }

  const directGroup = {
    ...selectBaseOption,
    name: '直连',
    url: directTestUrl,
    'default-selected': '🇨🇳 直连 | IPv4优先',
    proxies: directProxies.map((p) => p.name),
    icon: `${iconBaseUrl}flag/China.svg`,
    hidden: hideManualSelectGroupEnabled,
  };

  const [defaultGroup, ...serviceGroups] = functionalGroups;
  const orderedGroups = [
    defaultGroup,
    ...sortByGroupOrder([
      ...serviceGroups,
      directGroup,
      ...generatedRegionGroups,
    ]),
  ];

  return {
    orderedGroups,
    earlyRules,
    functionalRules,
    functionalProcessRules,
    functionalIpRules,
    priorityRules,
    dnsPolicyEntries,
    finalRuleProviders,
    enabledGroupNames: new Set(orderedGroups.map((g) => g.name)),
  };
}

const commonDnsList = [
  '223.5.5.5',
  '223.6.6.6',
  '2400:3200::1',
  '2400:3200:baba::1',
  'alidns',

  '119.29.29.29',
  '119.28.28.28',
  '182.254.116.116',
  '182.254.118.118',
  '1.12.12.12',
  '120.53.53.53',
  '2402:4e00::',
  '2402:4e00:1::',
  'doh.pub',
  'dot.pub',
  'dns.pub',
  'dnspod',

  '114.114.114.114',
  '114.114.115.115',
  '114.114.114.119',
  '114.114.115.119',
  '114.114.114.110',
  '114.114.115.110',

  '180.76.76.76',
  '2400:da00::6666',
  'dns.baidu',

  '1.2.4.8',
  '210.2.4.8',
  '2001:dc7:1000::1',
  'cnnic',

  '101.226.4.6',
  '218.30.118.6',
  '123.125.81.6',
  '140.207.198.6',
  '2400:8800:1::6',
  '2400:8800:2::6',
  'doh.360',
  'dot.360',
  'dns.360',

  '180.184.1.1',
  '180.184.2.2',

  '117.50.11.11',
  '117.50.22.22',
  '52.80.66.66',
  '117.50.10.10',
  '52.80.52.52',
  '117.50.60.30',
  '52.80.60.30',
  '2400:7fc0:849e:200::4',
  '2404:c2c0:85d8:901::4',
  '2400:7fc0:849e:200::8',
  '2404:c2c0:85d8:901::8',
  'onedns.net',

  '101.6.6.6',
  '2001:da8::666',
  '2402:f000:1:416:101:6:6:6',
  'tuna.tsinghua',

  '101.101.101.101',
  '101.102.103.104',
  '2001:de4::101',
  '2001:de4::102',
  'twnic',

  '240c::6666',
  '240c::6644',

  '202.141.162.123',
  '202.141.178.13',

  '1.1.1.1',
  '1.0.0.1',
  '1.1.1.2',
  '1.0.0.2',
  '1.1.1.3',
  '1.0.0.3',
  '2606:4700:4700::1111',
  '2606:4700:4700::1001',
  '2606:4700:4700::1112',
  '2606:4700:4700::1002',
  '2606:4700:4700::1113',
  '2606:4700:4700::1003',
  'dns.cloudflare',
  'cloudflare-dns',
  'one.one.one.one',

  '8.8.8.8',
  '8.8.4.4',
  '2001:4860:4860::8888',
  '2001:4860:4860::8844',
  '2001:4860:4860::6464',
  '2001:4860:4860::64',
  'dns.google',

  '9.9.9.9',
  '9.9.9.10',
  '9.9.9.11',
  '149.112.112.112',
  '149.112.112.9',
  '149.112.112.10',
  '149.112.112.11',
  '2620:fe::fe',
  '2620:fe::9',
  '2620:fe::fe:9',
  '2620:fe::10',
  '2620:fe::fe:10',
  '2620:fe::11',
  '2620:fe::fe:11',
  'quad9',

  '208.67.222.222',
  '208.67.220.220',
  '208.67.222.123',
  '208.67.220.123',
  '2620:119:35::35',
  '2620:119:53::53',
  '2620:119:35::123',
  '2620:119:53::123',
  '2620:119:fc::2',
  '2620:119:fc::3',
  '2620:119:fc::4',
  'opendns',

  '94.140.14.14',
  '94.140.15.15',
  '94.140.14.15',
  '94.140.15.16',
  '94.140.14.140',
  '94.140.14.141',
  '2a10:50c0::ad1:ff',
  '2a10:50c0::ad2:ff',
  '2a10:50c0::bad1:ff',
  '2a10:50c0::bad2:ff',
  '2a10:50c0::1:ff',
  '2a10:50c0::2:ff',
  'adguard',

  '76.76.2.0',
  '76.76.10.0',
  '76.76.2.11',
  '2606:1a40::',
  '2606:1a40:1::',
  '2606:1a40::11',
  'controld',

  '76.76.19.19',
  '76.223.122.150',

  '185.228.168.9',
  '185.228.169.9',
  '185.228.168.10',
  '185.228.169.11',
  '185.228.168.168',
  '185.228.169.168',
  '2a0d:2a00:1::2',
  '2a0d:2a00:2::2',
  '2a0d:2a00:1::',
  '2a0d:2a00:2::',
  '2a0d:2a00:1::1',
  '2a0d:2a00:2::1',
  'cleanbrowsing',

  '77.88.8.8',
  '77.88.8.1',
  '77.88.8.88',
  '77.88.8.2',
  '77.88.8.7',
  '77.88.8.3',
  '2a02:6b8::feed:0ff',
  '2a02:6b8:0:1::feed:0ff',
  '2a02:6b8::feed:bad',
  '2a02:6b8:0:1::feed:bad',
  '2a02:6b8::feed:a11',
  '2a02:6b8:0:1::feed:a11',
  'yandex',

  '156.154.70.1',
  '156.154.71.1',
  '156.154.70.2',
  '156.154.71.2',
  '2610:a1:1018::1',
  '2610:a1:1019::1',

  '194.242.2.2',
  '194.242.2.3',
  '194.242.2.4',
  '194.242.2.5',
  '194.242.2.6',
  '194.242.2.9',
  '2a07:e340::2',
  '2a07:e340::3',
  '2a07:e340::4',
  '2a07:e340::5',
  '2a07:e340::6',
  '2a07:e340::9',
  'mullvad',

  '74.82.42.42',
  '2001:470:20::2',

  '185.222.222.222',
  '45.11.45.11',
  '2a09::',
  '2a11::',
  'dns.sb',

  'nextdns',
  'dns.apple',
];

const commonDnsIps = new Set(commonDnsList.filter(isIpAddress).map(canonicalIp));
const commonDnsKeywords = commonDnsList.filter((dns) => !isIpAddress(dns));

function canonicalIp(ip) {
  if (!ip.includes(':')) return ip;
  const halves = ip.split('::');
  if (halves.length > 2) return ip;
  const head = halves[0] ? halves[0].split(':') : [];
  const tail = halves.length === 2 && halves[1] ? halves[1].split(':') : [];
  const fill = 8 - head.length - tail.length;
  if (halves.length === 2 ? fill < 1 : fill !== 0) return ip;
  const groups = [...head, ...Array(halves.length === 2 ? fill : 0).fill('0'), ...tail];
  if (!groups.every((group) => /^[0-9a-f]{1,4}$/.test(group))) return ip;
  const parts = groups.map((group) => parseInt(group, 16).toString(16));
  let bestStart = -1;
  let bestLength = 1;
  for (let i = 0; i < 8; ) {
    if (parts[i] !== '0') {
      i++;
      continue;
    }
    let j = i;
    while (j < 8 && parts[j] === '0') j++;
    if (j - i > bestLength) {
      bestStart = i;
      bestLength = j - i;
    }
    i = j;
  }
  if (bestStart < 0) return parts.join(':');
  return `${parts.slice(0, bestStart).join(':')}::${parts.slice(bestStart + bestLength).join(':')}`;
}

function dnsHost(dns) {
  let host = dns.replace(/^[a-z][a-z0-9+.-]*:\/\//, '').split(/[/?#]/, 1)[0];
  host = host.slice(host.lastIndexOf('@') + 1);
  const bracketed = host.match(/^\[([^\]]*)\]/);
  if (bracketed) return bracketed[1];
  return host.indexOf(':') === host.lastIndexOf(':') ? host.split(':')[0] : host;
}

const chinaDNS = ['https://223.5.5.5/dns-query#DIRECT', 'https://doh.pub/dns-query#DIRECT'];
const douyinDNS = ['180.184.1.1#DIRECT', '180.184.2.2#DIRECT'];
const policyDNS = (group) => [`https://8.8.8.8/dns-query#${group}`, `https://1.1.1.1/dns-query#${group}`];
const foreignDNS = policyDNS('默认代理');
const defaultDNS = ['223.6.6.6#DIRECT', '119.29.29.29#DIRECT'];
const proxyServerDNS = [
  'https://223.5.5.5/dns-query#DIRECT',
  'https://doh.pub/dns-query#DIRECT',
];

const snifferConfig = {
  enable: true,
  'force-dns-mapping': true,
  'parse-pure-ip': true,
  'override-destination': true,
  sniff: {
    HTTP: {
      ports: ['80', '8080-8880'],
    },
    TLS: {
      ports: ['443', '8443'],
    },
    QUIC: {
      ports: ['443', '8443'],
    },
  },
  'skip-domain': [
    'Mijia Cloud',
    '+.push.apple.com',
    '+.cable.auth.com',
  ],
  'skip-dst-address': [
    '91.105.192.0/23',
    '91.108.4.0/22',
    '91.108.8.0/21',
    '91.108.16.0/21',
    '91.108.56.0/22',
    '95.161.64.0/20',
    '149.154.160.0/20',
    '185.76.151.0/24',
    '194.221.250.50/32',
    '2001:67c:4e0::/44',
    '2001:b28:f230::/44',
    '2a0a:f280::/29',
    '127.0.0.0/8',
    '10.0.0.0/8',
    '172.16.0.0/12',
    '192.168.0.0/16',
    '100.64.0.0/10',
    '169.254.0.0/16',
    '::1/128',
    'fc00::/7',
    'fe80::/10',
  ],
};

function hostSpecificity(pattern) {
  if (pattern.startsWith('+.')) return 2;
  if (pattern.startsWith('.')) return 1;
  if (pattern.includes('*')) return 0;
  return 3;
}

function matchDomainPattern(pattern, domains) {
  pattern = pattern.toLowerCase();

  if (!pattern.includes('*') && !pattern.startsWith('+.') && !pattern.startsWith('.')) {
    return typeof domains === 'string'
      ? domains.toLowerCase() === pattern
      : [...domains].some((d) => d.toLowerCase() === pattern);
  }

  const domainList = typeof domains === 'string' ? [domains.toLowerCase()] : [...domains].map((d) => d.toLowerCase());

  if (pattern.startsWith('+.')) {
    const suffix = pattern.slice(2);
    return domainList.some((domain) => domain === suffix || domain.endsWith(`.${suffix}`));
  }

  if (pattern.startsWith('.')) {
    const suffix = pattern.slice(1);
    return domainList.some((domain) => domain !== suffix && domain.endsWith(`.${suffix}`));
  }

  const patternParts = pattern.split('.');
  return domainList.some((domain) => {
    const domainParts = domain.split('.');
    return (
      patternParts.length === domainParts.length &&
      patternParts.every((part, index) => part === '*' || part === domainParts[index])
    );
  });
}

function createDomainMatcher(domains) {
  const exact = new Set();
  const suffixes = new Set();
  const properSuffixes = new Set();
  const splitDomains = [];

  for (const raw of domains) {
    const domain = raw.toLowerCase();
    if (exact.has(domain)) continue;
    exact.add(domain);
    const parts = domain.split('.');
    splitDomains.push(parts);
    suffixes.add(domain);
    for (let i = 1; i < parts.length; i++) {
      const suffix = parts.slice(i).join('.');
      suffixes.add(suffix);
      properSuffixes.add(suffix);
    }
  }

  let wildcardIndex = null;
  const candidatesOf = (key) => {
    if (!wildcardIndex) {
      wildcardIndex = new Map();
      for (const parts of splitDomains) {
        for (let i = 0; i <= parts.length; i++) {
          const indexKey = `${parts.length}:${parts.slice(i).join('.')}`;
          const list = wildcardIndex.get(indexKey);
          if (list) list.push(parts);
          else wildcardIndex.set(indexKey, [parts]);
        }
      }
    }
    return wildcardIndex.get(key) || [];
  };

  return (rawPattern) => {
    const pattern = String(rawPattern).toLowerCase();
    if (pattern.startsWith('+.')) return suffixes.has(pattern.slice(2));
    if (pattern.startsWith('.')) return properSuffixes.has(pattern.slice(1));
    if (!pattern.includes('*')) return exact.has(pattern);

    const patternParts = pattern.split('.');
    const key = `${patternParts.length}:${patternParts.slice(patternParts.lastIndexOf('*') + 1).join('.')}`;
    return candidatesOf(key).some((parts) =>
      patternParts.every((part, index) => part === '*' || part === parts[index]),
    );
  };
}

function createHostFinder(hostEntries) {
  const exact = new Map();
  const plus = new Map();
  const dot = new Map();
  const wildcards = [];

  hostEntries.forEach((entry, index) => {
    const pattern = entry[0].toLowerCase();
    const level = hostSpecificity(pattern);
    if (level === 0) {
      wildcards.push(entry);
      return;
    }
    const [map, key] = level === 3 ? [exact, pattern] : level === 2 ? [plus, pattern.slice(2)] : [dot, pattern.slice(1)];
    if (!map.has(key)) map.set(key, { entry, index });
  });

  const firstOf = (map, keys) => {
    let found = null;
    for (const key of keys) {
      const item = map.get(key);
      if (item && (!found || item.index < found.index)) found = item;
    }
    return found?.entry;
  };

  return (domain) => {
    const exactEntry = exact.get(domain)?.entry;
    if (exactEntry) return exactEntry;

    const parts = domain.split('.');
    const suffixes = parts.map((_, i) => parts.slice(i).join('.'));
    return (
      firstOf(plus, suffixes) ??
      firstOf(dot, suffixes.slice(1)) ??
      wildcards.find(([pattern]) => matchDomainPattern(pattern, domain))
    );
  };
}

function applyHostsToProxies(proxies, hosts) {
  if (!hosts || typeof hosts !== 'object') return proxies;

  const hostEntries = Object.entries(hosts)
    .filter(
      ([, value]) => (typeof value === 'string' && value.length > 0) || (Array.isArray(value) && value.length > 0),
    )
    .sort((a, b) => hostSpecificity(b[0]) - hostSpecificity(a[0]));

  if (hostEntries.length === 0) return proxies;

  const targetOf = (value) => {
    if (Array.isArray(value)) value = value.find((v) => typeof v === 'string' && v.length > 0);
    return typeof value === 'string' && value.length > 0 ? value : null;
  };

  const findHost = createHostFinder(hostEntries);
  const resolveCache = new Map();
  const resolve = (server) => {
    const cached = resolveCache.get(server);
    if (cached !== undefined) return cached;

    const seen = new Set();
    let current = server.toLowerCase();
    let result = server;
    while (!seen.has(current)) {
      seen.add(current);
      const entry = findHost(current);
      const target = entry && targetOf(entry[1]);
      if (!target) break;
      result = target;
      current = target.toLowerCase();
    }
    resolveCache.set(server, result);
    return result;
  };

  return proxies.map((proxy) => {
    if (typeof proxy.server !== 'string') return proxy;
    const server = resolve(proxy.server);
    return server === proxy.server ? proxy : { ...proxy, server };
  });
}

function stripDnsSuffix(dns) {
  const str = String(dns);
  const hashIndex = str.indexOf('#');
  if (hashIndex === -1) return str;

  const prefix = str.slice(0, hashIndex).trim();
  const suffix = str
    .slice(hashIndex + 1)
    .toLowerCase()
    .trim();

  if (suffix.includes('direct') || suffix.includes('直连')) return `${prefix}#DIRECT`;

  return prefix;
}

function isIpAddress(server) {
  return /^\d{1,3}(\.\d{1,3}){3}$/.test(server) || server.includes(':');
}

function simplifyDomainPolicy(policy) {
  const groups = Map.groupBy(
    Object.entries(policy).map(([domain, dns]) => ({
      domain,
      dns,
      dnsKey: JSON.stringify(Array.isArray(dns) ? dns.toSorted() : dns),
    })),
    ({ domain }) => {
      const parts = domain.split('.');
      return domain.startsWith('+.') || domain.startsWith('.') || domain.includes('*') || parts.length < 3
        ? `keep:${domain}`
        : parts.slice(-2).join('.');
    },
  );

  const result = {};

  for (const [suffix, domains] of groups) {
    const firstDnsKey = domains[0].dnsKey;
    const sameDns = domains.every(({ dnsKey }) => dnsKey === firstDnsKey);

    if (domains.length >= 2 && sameDns) {
      result[`+.${suffix}`] = domains[0].dns;
    } else {
      for (const { domain, dns } of domains) {
        result[domain] = dns;
      }
    }
  }

  return result;
}

function buildDnsAndHostsConfig(config, filteredProxies, dnsPolicyEntries) {
  const minimalModeEnabled = ruleOptionsEnable.极简国内外分流模式;
  const originalDnsConfig = config.dns || {};

  const listenMatch =
    typeof originalDnsConfig.listen === 'string'
      ? originalDnsConfig.listen.trim().toLowerCase().match(/^(?:\[([^\]]*)\]|([^:]*)):(\d+)$/)
      : null;
  const listenHost = listenMatch ? canonicalIp(listenMatch[1] ?? listenMatch[2]) : '';
  const listenPort = listenMatch?.[3] ?? '';
  const isLoopbackHost = (host) => host === '127.0.0.1' || host === '::1' || host === 'localhost';
  const isListenDns = (dns) => {
    if (!listenPort || dns == null) return false;
    const raw = String(dns).trim().toLowerCase().split('#', 1)[0].trim();
    const m = raw.match(/^(?:(udp|tcp):\/\/)?(?:[^/?#@]*@)?(?:\[([^\]]*)\]|([^:/?#]+))(?::(\d+))?(?:[/?]|$)/);
    if (!m || (m[4] || '53') !== listenPort) return false;
    const host = canonicalIp(m[2] ?? m[3]);
    return (
      host === listenHost ||
      (isLoopbackHost(host) &&
        (listenHost === '' || listenHost === '0.0.0.0' || listenHost === '::' || isLoopbackHost(listenHost)))
    );
  };

  const proxyServerNameservers = originalDnsConfig['proxy-server-nameserver'] || [];
  const proxyPolicyValues = Object.values(originalDnsConfig['proxy-server-nameserver-policy'] || {}).flat();

  const shouldRewriteByHosts = [...proxyServerNameservers, ...proxyPolicyValues].some(isListenDns);
  const mappedProxies = shouldRewriteByHosts ? applyHostsToProxies(filteredProxies, config.hosts) : filteredProxies;

  const proxyDomains = new Set(
    mappedProxies
      .filter((proxy) => typeof proxy.server === 'string')
      .map((proxy) => proxy.server.toLowerCase())
      .filter((server) => !isIpAddress(server)),
  );

  const matchProxyDomain = createDomainMatcher(proxyDomains);

  const isCommonDns = (dns) => {
    const value = String(dns).trim().toLowerCase();
    if (value === 'system' || value === 'system://') return true;

    const host = dnsHost(value);
    return commonDnsIps.has(canonicalIp(host)) || commonDnsKeywords.some((keyword) => host.includes(keyword));
  };

  const privateDNS = [
    ...new Set(
      [...(originalDnsConfig.nameserver || []), ...proxyServerNameservers]
        .map(stripDnsSuffix)
        .filter((dns) => dns.length > 0 && !isCommonDns(dns) && !isListenDns(dns)),
    ),
  ];

  const matchedProxyPolicy = {};
  for (const [domain, dns] of Object.entries({
    ...originalDnsConfig['nameserver-policy'],
    ...originalDnsConfig['proxy-server-nameserver-policy'],
  })) {
    if (!matchProxyDomain(domain) || dns == null) continue;

    const stripedDns = Array.isArray(dns)
      ? dns.map(stripDnsSuffix).filter((d) => d.length > 0 && !isListenDns(d))
      : stripDnsSuffix(dns);
    if (Array.isArray(stripedDns) ? stripedDns.length === 0 : !stripedDns || isListenDns(stripedDns)) continue;

    matchedProxyPolicy[domain] = stripedDns;
  }

  if (privateDNS.length > 0) {
    const coveredPatterns = Object.keys(matchedProxyPolicy);
    for (const domain of proxyDomains) {
      if (!coveredPatterns.some((pattern) => matchDomainPattern(pattern, domain))) {
        matchedProxyPolicy[domain] = privateDNS;
      }
    }
  }

  const matchedPolicyDomains = Object.keys(matchedProxyPolicy);
  const proxyServerPolicy =
    proxyDomains.size === matchedPolicyDomains.length &&
      matchedPolicyDomains.every((domain) => proxyDomains.has(domain.toLowerCase()))
      ? simplifyDomainPolicy(matchedProxyPolicy)
      : matchedProxyPolicy;

  const originalFakeIpFilter = originalDnsConfig['fake-ip-filter'] || [];
  const proxyFakeIpFilter = originalFakeIpFilter.filter(matchProxyDomain);

  // 独立 DoH 出口隔离：Passkey、各 AI 独立策略组、Wi-Fi Calling、国内白名单清晰分流
  const nameserverPolicy = {
    '*': 'system',
    'rule-set:private': 'system',
    '+.cable.auth.com': chinaDNS,
    '+.ua5v.com': ['https://8.8.8.8/dns-query#默认代理', 'tcp://8.8.8.8#默认代理'],
    '+.pub.3gppnetwork.org': ['https://8.8.8.8/dns-query#默认代理'],
    'rule-set:douyin': douyinDNS,
  };

  for (const [key, servers] of dnsPolicyEntries) {
    nameserverPolicy[key] ??= servers;
  }

  nameserverPolicy[`rule-set:${[...new Set(directDnsRuleProviders)].join(',')}`] = chinaDNS;

  const dns = {
    enable: true,
    ipv6: false,
    'cache-algorithm': 'arc',
    'default-nameserver': defaultDNS,
    'enhanced-mode': 'fake-ip',
    'fake-ip-filter': [
      '*',
      '+.cable.auth.com',
      'rule-set:cn',
      ...directDnsRuleProviders.filter((p) => p !== 'cn').map((provider) => `rule-set:${provider}`),
      'rule-set:private',
      'rule-set:fakeip_filter',
      'rule-set:connectcheck',
      ...(minimalModeEnabled ? [] : ruleOptionsEnable.FCM ? ['rule-set:googlefcm'] : []),
      ...proxyFakeIpFilter,
    ],
    'fake-ip-range': '198.18.0.1/15',
    'fake-ip-range6': '2001:2::1/48',
    nameserver: foreignDNS,
    'nameserver-policy': nameserverPolicy,
    'proxy-server-nameserver': proxyServerDNS,
    'direct-nameserver': chinaDNS,
    'direct-nameserver-follow-policy': true,
    ...(Object.keys(proxyServerPolicy).length > 0 && {
      'proxy-server-nameserver-policy': proxyServerPolicy,
    }),
  };

  const proxyHosts = Object.fromEntries(
    Object.entries(config.hosts && typeof config.hosts === 'object' ? config.hosts : {}).filter(
      ([pattern, value]) =>
        ((typeof value === 'string' && value.length > 0) || (Array.isArray(value) && value.length > 0)) &&
        matchProxyDomain(pattern),
    ),
  );

  const hosts = {
    ...proxyHosts,

    // 解决谷歌商店无法下载的问题
    'services.googleapis.cn': 'services.googleapis.com',

    'dns.alidns.com': ['223.5.5.5', '223.6.6.6', '2400:3200::1', '2400:3200:baba::1'],
    'doh.pub': ['120.53.53.53', '1.12.12.12', '2402:4e00:1::', '2402:4e00::'],
  };

  return { dns, hosts, proxies: mappedProxies };
}

function buildProtectionRules(enabledGroupNames) {
  const gameTarget = enabledGroupNames.has('游戏') ? '游戏' : 'DIRECT';
  return [
    // 放行游戏主机 STUN，避免被 WebRTC 防泄漏拦截误杀
    `DOMAIN-SUFFIX,stun.playstation.net,${gameTarget}`,
    `DOMAIN-SUFFIX,srv.nintendo.net,${gameTarget}`,
    `DOMAIN-SUFFIX,xboxlive.com,${gameTarget}`,

    // WebRTC STUN 防真实 IP 泄漏（位于 ChatGPT LiveKit 之后，不影响语音通话）
    'AND,((NETWORK,UDP),(OR,((DST-PORT,3478),(DST-PORT,19302)))),REJECT',
    'DOMAIN-KEYWORD,stun.,REJECT',

    // YouTube QUIC 抑制（强制回落 TCP 提速稳流）
    'AND,((NETWORK,UDP),(OR,((DOMAIN-SUFFIX,googlevideo.com),(DOMAIN-SUFFIX,youtube.com)))),REJECT',

    // 拦截常见 HTTPDNS 绕过分流（逼 App 走标准域名分流）
    'IP-CIDR,203.107.1.0/24,REJECT,no-resolve',
    'AND,((IP-CIDR,119.29.29.29/32,no-resolve),(NETWORK,TCP)),REJECT',
    'DOMAIN-SUFFIX,httpdns.aliyuncs.com,REJECT',
  ];
}

/**
 * 主入口：覆写机场订阅配置，生成完整怼怼云白名单 Mihomo 配置
 */
function main(config) {
  const newConfig = {};

  const filteredProxies = filterAndNormalizeProxies(config);

  const generatedRegionGroups = ruleOptionsEnable.极简国内外分流模式
    ? []
    : buildRegionGroups(filteredProxies);

  const {
    orderedGroups,
    earlyRules,
    functionalRules,
    functionalProcessRules,
    functionalIpRules,
    priorityRules,
    dnsPolicyEntries,
    finalRuleProviders,
    enabledGroupNames,
  } = buildFunctionalGroups(filteredProxies, generatedRegionGroups);

  const { dns, hosts, proxies: mappedProxies } = buildDnsAndHostsConfig(config, filteredProxies, dnsPolicyEntries);

  newConfig.dns = dns;
  newConfig.hosts = hosts;
  newConfig.sniffer = snifferConfig;

  newConfig.profile = {
    'store-selected': true,
    'store-fake-ip': true,
  };

  newConfig.ntp = {
    enable: true,
    'write-to-system': false,
    server: 'ntp.aliyun.com',
    port: 123,
    interval: 360,
  };

  newConfig.proxies = [...mappedProxies, ...directProxies];
  newConfig['proxy-groups'] = orderedGroups;
  newConfig['rule-providers'] = finalRuleProviders;

  const minimalModeEnabled = ruleOptionsEnable.极简国内外分流模式;
  const protectionRules = minimalModeEnabled ? [] : buildProtectionRules(enabledGroupNames);

  newConfig.rules = [
    ...prefixRules,
    ...priorityRules,
    ...(ruleOptionsEnable.禁用内核QUIC流量 ? blockQuicRules : []),
    ...earlyRules,
    ...protectionRules,
    ...functionalProcessRules,
    ...functionalRules,
    ...directRules,
    'RULE-SET,geolocation-!cn,默认代理',
    'RULE-SET,cn_ip,直连,no-resolve',
    'RULE-SET,private_ip,DIRECT,no-resolve',
    ...functionalIpRules,
    'MATCH,默认代理',
  ];

  return newConfig;
}

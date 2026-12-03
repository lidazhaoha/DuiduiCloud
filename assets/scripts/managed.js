/**
 * 怼怼云专属白名单托管脚本 (DuiduiCloud Whitelist Managed Script)
 * 1:1 对齐妙妙屋 Clash 白名单订阅配置与「白名单怼怼好宝贝」防风控架构
 *
 * 特点：
 * - 纯手动 select 扁平直达 24 个策略组（不生成任何地区过滤子组、不生成自动测速组、不套娃默认代理/直连组）
 * - 每个业务组直接平铺订阅里的全部节点，保留原节点名称与顺序，同时支持智能清洗广告/到期信息节点
 * - 完整保留妙妙屋白名单规则集（blackmatrix7 via jsDelivr + skk + Loyalsoldier）与全部防风控细节
 * - 内置 AI 加密 DoH 隔离（respect-rules: true + 8.8.8.8→Claude / 1.1.1.1→ChatGPT / 1.0.0.1→Apple AI；cable.auth.com 保持国内直连）
 * - 完整兼容 DuiduiCloud 托管模式 ⚙️ 开关面板、拖拽排序与自定义分流
 */

const iconBaseUrl = 'https://cdn.jsdelivr.net/gh/appshubcc/Qure_Style_SVG@main/icon/svg/';
const bm7Base = 'https://cdn.jsdelivr.net/gh/blackmatrix7/ios_rule_script@master/rule/Clash/';
const skkBase = 'https://ruleset.skk.moe/Clash/';
const loyalBase = 'https://cdn.jsdelivr.net/gh/Loyalsoldier/clash-rules@release/';
const ruleSetBaseUrl = 'https://cdn.jsdelivr.net/gh/appshubcc/bett-rules@meta/geo/';

const Compatible_With_Bettbox = { ruleOptionsEnable: true };

const ruleOptionsEnable = {
  // 22 个业务分流策略组（均可在托管选项齿轮中单独开关；「节点」与「漏网之鱼」常驻）
  'Claude': true,
  'ChatGPT': true,
  'Gemini & Agent': true,
  'Apple AI': true,
  'Apple': true,
  'Google': true,
  'GitHub': true,
  'Telegram': true,
  'Twitter': true,
  'Meta': true,
  'TikTok': true,
  'PayPal': true,
  'Bybit': true,
  'YouTube': true,
  '国外流媒体': true,
  '电影': true,
  '哔哩哔哩': true,
  '小红书': true,
  '抖音': true,
  '游戏': true,
  'speedtest': true,
  '下载选项': true,

  // 全局行为开关
  '基础广告与劫持拦截': true,
  'WebRTC 防泄漏与 YouTube 禁 QUIC': true,
  'AI 加密 DoH 隔离': true,
  '过滤广告与到期提示节点': true,
};

const serviceConfigs = [
  { name: 'Claude', icon: `${iconBaseUrl}common/Claude.svg`, head: ['节点'] },
  { name: 'ChatGPT', icon: `${iconBaseUrl}common/ChatGPT.svg`, head: ['节点'] },
  { name: 'Gemini & Agent', icon: `${iconBaseUrl}common/Gemini.svg`, head: ['节点'] },
  { name: 'Apple AI', icon: `${iconBaseUrl}common/Apple.svg`, head: ['节点'] },
  { name: 'Apple', icon: `${iconBaseUrl}common/iCloud.svg`, head: ['DIRECT', '节点'] },
  { name: 'Google', icon: `${iconBaseUrl}common/Google.svg`, head: ['节点', 'DIRECT'] },
  { name: 'GitHub', icon: `${iconBaseUrl}common/GitHub.svg`, head: ['节点', 'DIRECT'] },
  { name: 'Telegram', icon: `${iconBaseUrl}common/Telegram.svg`, head: ['节点', 'DIRECT'] },
  { name: 'Twitter', icon: `${iconBaseUrl}common/Twitter.svg`, head: ['节点', 'DIRECT'] },
  { name: 'Meta', icon: `${iconBaseUrl}common/Meta.svg`, head: ['节点', 'DIRECT'] },
  { name: 'TikTok', icon: `${iconBaseUrl}common/TikTok.svg`, head: ['节点', 'DIRECT'] },
  { name: 'PayPal', icon: `${iconBaseUrl}common/PayPal.svg`, head: ['节点', 'DIRECT'] },
  { name: 'Bybit', icon: `${iconBaseUrl}common/Bybit.svg`, head: ['节点', 'DIRECT'] },
  { name: 'YouTube', icon: `${iconBaseUrl}common/YouTube.svg`, head: ['节点', 'DIRECT'] },
  { name: '国外流媒体', icon: `${iconBaseUrl}common/ForeignMedia.svg`, head: ['节点', 'DIRECT'] },
  { name: '电影', icon: `${iconBaseUrl}common/Emby.svg`, head: ['DIRECT', '节点'] },
  { name: '哔哩哔哩', icon: `${iconBaseUrl}common/Bilibili.svg`, head: ['DIRECT', '节点'] },
  { name: '小红书', icon: `${iconBaseUrl}common/Xiaohongshu.svg`, head: ['DIRECT', '节点'] },
  { name: '抖音', icon: `${iconBaseUrl}common/Douyin.svg`, head: ['节点', 'DIRECT'] },
  { name: '游戏', icon: `${iconBaseUrl}common/Xbox.svg`, head: ['DIRECT', '节点'] },
  { name: 'speedtest', icon: `${iconBaseUrl}common/Speedtest.svg`, head: ['DIRECT', '节点'] },
  { name: '下载选项', icon: `${iconBaseUrl}common/Download.svg`, head: ['DIRECT', '节点'] },
];

Compatible_With_Bettbox.policyGroupOptions = serviceConfigs.map((svc) => svc.name);

const customRoutes = typeof bettboxRoutes !== 'undefined' && Array.isArray(bettboxRoutes) ? bettboxRoutes : [];
const groupOrder = typeof bettboxOrder !== 'undefined' && Array.isArray(bettboxOrder) ? bettboxOrder : [];

const excludeNodePattern =
  /剩余|流量|到期|过期|重置|官网|网址|群|频道|电报|客服|联系|邮箱|工单|推荐|不支持|教程|说明|提示|通知|更新|维护|公益|返利|邀请|失联|没网|国际区|-----|\btraffic\b|\bexpire\b|https?:\/\/|t\.me\/|@/iu;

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

function dedupe(list) {
  const seen = new Set();
  const out = [];
  for (const item of list) {
    if (!item || seen.has(item)) continue;
    seen.add(item);
    out.push(item);
  }
  return out;
}

function makeProvider(url, path, { behavior = 'classical', format = 'yaml', interval = 86400 } = {}) {
  return {
    type: 'http',
    behavior,
    format,
    url,
    path,
    interval,
  };
}

const ALL_RULE_PROVIDERS = {
  // 金融
  PayPal: makeProvider(`${bm7Base}PayPal/PayPal.yaml`, './ruleset/PayPal.yaml'),
  // 社交与 Meta
  Facebook: makeProvider(`${bm7Base}Facebook/Facebook.yaml`, './ruleset/Facebook.yaml'),
  Instagram: makeProvider(`${bm7Base}Instagram/Instagram.yaml`, './ruleset/Instagram.yaml'),
  Whatsapp: makeProvider(`${bm7Base}Whatsapp/Whatsapp.yaml`, './ruleset/Whatsapp.yaml'),
  // 广告与劫持拦截（后台静默 REJECT）
  Reject_SKK: makeProvider(`${skkBase}domainset/reject.txt`, './ruleset/reject_skk.list', {
    behavior: 'domain',
    format: 'text',
  }),
  Hijacking: makeProvider(`${bm7Base}Hijacking/Hijacking.yaml`, './ruleset/Hijacking.yaml'),
  // 抖音、小红书与京东
  DouYin: makeProvider(`${bm7Base}DouYin/DouYin.yaml`, './ruleset/DouYin.yaml'),
  XiaoHongShu: makeProvider(`${bm7Base}XiaoHongShu/XiaoHongShu.yaml`, './ruleset/XiaoHongShu.yaml'),
  JingDong: makeProvider(`${bm7Base}JingDong/JingDong.yaml`, './ruleset/JingDong.yaml'),
  // AI
  Gemini: makeProvider(`${bm7Base}Gemini/Gemini.yaml`, './ruleset/Gemini.yaml'),
  AI_Extra: makeProvider(`${skkBase}non_ip/ai.txt`, './ruleset/ai_extra.list', {
    behavior: 'classical',
    format: 'text',
  }),
  // 常见海外服务与测速
  Telegram: makeProvider(`${bm7Base}Telegram/Telegram.yaml`, './ruleset/Telegram.yaml'),
  Twitter: makeProvider(`${bm7Base}Twitter/Twitter.yaml`, './ruleset/Twitter.yaml'),
  YouTube: makeProvider(`${bm7Base}YouTube/YouTube.yaml`, './ruleset/YouTube.yaml'),
  Google: makeProvider(`${bm7Base}Google/Google.yaml`, './ruleset/Google.yaml'),
  TikTok: makeProvider(`${bm7Base}TikTok/TikTok.yaml`, './ruleset/TikTok.yaml'),
  GitHub: makeProvider(`${bm7Base}GitHub/GitHub.yaml`, './ruleset/GitHub.yaml'),
  Speedtest: makeProvider(`${bm7Base}Speedtest/Speedtest.yaml`, './ruleset/Speedtest.yaml'),
  // 影音流媒体与电影
  Emby: makeProvider(`${bm7Base}Emby/Emby.yaml`, './ruleset/Emby.yaml'),
  Netflix: makeProvider(`${bm7Base}Netflix/Netflix.yaml`, './ruleset/Netflix.yaml'),
  Disney: makeProvider(`${bm7Base}Disney/Disney.yaml`, './ruleset/Disney.yaml'),
  PrimeVideo: makeProvider(`${bm7Base}PrimeVideo/PrimeVideo.yaml`, './ruleset/PrimeVideo.yaml'),
  Hulu: makeProvider(`${bm7Base}Hulu/Hulu.yaml`, './ruleset/Hulu.yaml'),
  HuluJP: makeProvider(`${bm7Base}HuluJP/HuluJP.yaml`, './ruleset/HuluJP.yaml'),
  HBO: makeProvider(`${bm7Base}HBO/HBO.yaml`, './ruleset/HBO.yaml'),
  Peacock: makeProvider(`${bm7Base}Peacock/Peacock.yaml`, './ruleset/Peacock.yaml'),
  ParamountPlus: makeProvider(`${bm7Base}ParamountPlus/ParamountPlus.yaml`, './ruleset/ParamountPlus.yaml'),
  Spotify: makeProvider(`${bm7Base}Spotify/Spotify.yaml`, './ruleset/Spotify.yaml'),
  TIDAL: makeProvider(`${bm7Base}TIDAL/TIDAL.yaml`, './ruleset/TIDAL.yaml'),
  BiliBili: makeProvider(`${bm7Base}BiliBili/BiliBili.yaml`, './ruleset/BiliBili.yaml'),
  GlobalMedia: makeProvider(`${bm7Base}GlobalMedia/GlobalMedia_Classical.yaml`, './ruleset/GlobalMedia.yaml'),
  // 游戏
  GameDownloadCN: makeProvider(`${bm7Base}Game/GameDownloadCN/GameDownloadCN.yaml`, './ruleset/GameDownloadCN.yaml'),
  Roblox: makeProvider(`${bm7Base}Game/Roblox/Roblox.yaml`, './ruleset/Roblox.yaml'),
  Game: makeProvider(`${bm7Base}Game/Game.yaml`, './ruleset/Game.yaml'),
  // 苹果与下载
  iCloud: makeProvider(`${bm7Base}iCloud/iCloud.yaml`, './ruleset/iCloud.yaml'),
  Apple: makeProvider(`${bm7Base}Apple/Apple_Classical.yaml`, './ruleset/Apple_Classical.yaml'),
  Download: makeProvider(`${bm7Base}Download/Download.yaml`, './ruleset/Download.yaml'),
  // 中国大陆白名单
  Private: makeProvider(`${loyalBase}private.txt`, './ruleset/private.yaml', {
    behavior: 'domain',
    format: 'yaml',
  }),
  Domestic_SKK: makeProvider(`${skkBase}non_ip/domestic.txt`, './ruleset/domestic_skk.list', {
    behavior: 'classical',
    format: 'text',
  }),
  Domestic_CDN_SKK: makeProvider(`${skkBase}non_ip/domestic_cdn.txt`, './ruleset/domestic_cdn_skk.list', {
    behavior: 'classical',
    format: 'text',
  }),
  Direct: makeProvider(`${loyalBase}direct.txt`, './ruleset/direct.yaml', {
    behavior: 'domain',
    format: 'yaml',
  }),
  Domestic_IP_SKK: makeProvider(`${skkBase}ip/domestic.txt`, './ruleset/domestic_ip_skk.list', {
    behavior: 'classical',
    format: 'text',
  }),
  CNCidr: makeProvider(`${loyalBase}cncidr.txt`, './ruleset/cncidr.yaml', {
    behavior: 'ipcidr',
    format: 'yaml',
  }),
  LanCidr: makeProvider(`${loyalBase}lancidr.txt`, './ruleset/lancidr.yaml', {
    behavior: 'ipcidr',
    format: 'yaml',
  }),
};

const builtInReservedNames = new Set([
  'GLOBAL',
  'DIRECT',
  'REJECT',
  'REJECT-DROP',
  'PASS',
  'COMPATIBLE',
  '节点',
  '漏网之鱼',
  ...serviceConfigs.map((svc) => svc.name),
]);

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

function prepareProxies(config, enabled) {
  const rawProxies = (Array.isArray(config.proxies) ? config.proxies : [])
    .filter((p) => p && typeof p === 'object' && p.name != null && String(p.name).trim())
    .map((p) => ({ ...p, name: String(p.name).trim() }));

  let cleaned = rawProxies.filter((p) => {
    const type = String(p.type ?? '').toLowerCase();
    if (type === 'direct' || type === 'reject' || type === 'rematch') return false;
    if (enabled['过滤广告与到期提示节点'] && excludeNodePattern.test(p.name)) return false;
    return true;
  });

  if (cleaned.length === 0) {
    cleaned = rawProxies.filter((p) => {
      const type = String(p.type ?? '').toLowerCase();
      return type !== 'direct' && type !== 'reject' && type !== 'rematch';
    });
  }

  const reserved = new Set([
    ...builtInReservedNames,
    ...customRoutes
      .filter((route) => route && typeof route.name === 'string' && Array.isArray(route.sets) && route.sets.length > 0)
      .map((route) => route.name),
  ]);

  const renameMap = new Map();
  const seenRaw = new Set();
  const usedNames = new Set();
  const normalized = [];

  for (const raw of cleaned) {
    if (seenRaw.has(raw.name)) continue;
    seenRaw.add(raw.name);

    const baseName = raw.name;
    let candidate = baseName;
    if (usedNames.has(candidate) || reserved.has(candidate)) {
      let index = 2;
      while (usedNames.has(`${baseName} ${index}`) || reserved.has(`${baseName} ${index}`)) index++;
      candidate = `${baseName} ${index}`;
    }
    if (candidate !== raw.name) {
      renameMap.set(raw.name, candidate);
    }
    usedNames.add(candidate);
    normalized.push(candidate === raw.name ? raw : { ...raw, name: candidate });
  }

  const groupMembers = new Map(
    (Array.isArray(config['proxy-groups']) ? config['proxy-groups'] : [])
      .filter((g) => g && g.name != null && Array.isArray(g.proxies))
      .map((g) => [String(g.name), g.proxies.map(String)]),
  );

  let valid = normalized
    .map((p) => fixDialerProxy(p, renameMap, usedNames, groupMembers))
    .filter(Boolean);

  for (;;) {
    const names = new Set(valid.map((p) => p.name));
    const next = valid.filter((p) => !p['dialer-proxy'] || names.has(p['dialer-proxy']));
    if (next.length === valid.length) break;
    valid = next;
  }

  return valid.map((p) => {
    const type = String(p.type ?? '').toLowerCase();
    const needsUdp =
      p.udp == null &&
      ((udpOptionalProxyTypes.has(type) &&
        !(type === 'masque' && String(p.network ?? '').toLowerCase() === 'h3-l4proxy')) ||
        (type === 'snell' && Number(p.version) >= 3));
    return needsUdp ? { ...p, udp: true } : p;
  });
}

function buildCustomRouteEntries(usedProxyNames, extraProviders) {
  const reserved = new Set([...builtInReservedNames, ...usedProxyNames]);
  const urlToName = new Map(Object.entries(ALL_RULE_PROVIDERS).map(([k, v]) => [v.url, k]));
  const entries = [];

  for (const route of customRoutes) {
    if (!route || typeof route.name !== 'string' || reserved.has(route.name) || !Array.isArray(route.sets)) continue;

    const rules = [];
    for (const set of route.sets) {
      if (!set || typeof set.tag !== 'string') continue;
      const isIp = set.type === 'geoip';
      const kind = isIp ? 'geoip' : 'geosite';
      const bundled = typeof set.url !== 'string';
      const url = bundled ? `${ruleSetBaseUrl}${kind}/${set.tag}.mrs` : set.url;
      const format = !bundled && ['yaml', 'text'].includes(set.format) ? set.format : 'mrs';
      const ext = format === 'text' ? 'list' : format;

      let providerName = urlToName.get(url);
      if (!providerName) {
        providerName = isIp ? `custom_${set.tag}_ip` : `custom_${set.tag}`;
        while (ALL_RULE_PROVIDERS[providerName] || extraProviders[providerName]) {
          providerName = `${providerName}_`;
        }
        extraProviders[providerName] = {
          type: 'http',
          behavior: isIp ? 'ipcidr' : 'domain',
          format,
          interval: 86400,
          url,
          path: `./ruleset/${kind}/${set.tag}.${ext}`,
          ...(bundled && { 'path-in-bundle': `geo/${kind}/${set.tag}.mrs` }),
        };
        urlToName.set(url, providerName);
      }
      rules.push(isIp ? `RULE-SET,${providerName},${route.name},no-resolve` : `RULE-SET,${providerName},${route.name}`);
    }

    if (rules.length === 0) continue;
    reserved.add(route.name);
    const isReject = route.target === 'REJECT';
    entries.push({
      name: route.name,
      icon: typeof route.icon === 'string' && route.icon ? route.icon : `${iconBaseUrl}common/Proxy.svg`,
      head: isReject
        ? ['REJECT', 'DIRECT', '节点']
        : route.target === 'DIRECT' || route.target === '直连'
          ? ['DIRECT', '节点']
          : ['节点', 'DIRECT'],
      rules,
    });
  }

  return entries;
}

function sortGroupsByOrder(groups) {
  if (!groupOrder.length) return groups;
  const rank = new Map(groupOrder.map((name, idx) => [name, idx]));
  let last = -1;
  const keyed = groups.map((g, idx) => {
    const r = rank.get(g.name);
    if (r !== undefined) last = r;
    return { g, idx, key: r ?? last + 0.5 };
  });
  keyed.sort((a, b) => a.key - b.key || a.idx - b.idx);
  return keyed.map((entry) => entry.g);
}

function buildDnsConfig(enabled) {
  const nameserverPolicy = {
    '+.cable.auth.com,ocsp.apple.com,ocsp2.apple.com,valid.apple.com,crl.apple.com,certs.apple.com': [
      'https://223.5.5.5/dns-query',
    ],
  };

  if (enabled['AI 加密 DoH 隔离']) {
    const dohGoogle = ['https://8.8.8.8/dns-query'];
    const dohCf1111 = ['https://1.1.1.1/dns-query'];
    const dohCf1001 = ['https://1.0.0.1/dns-query'];

    // 1. Claude 全家桶 & 验证/支付/风控遥测 -> 8.8.8.8 DoH（配合 respect-rules 走 Claude 组）
    nameserverPolicy[
      '+.anthropic.com,+.claude.ai,+.claude.com,+.clau.de,+.claudemcpclient.com,+.claudemcpcontent.com,+.claudeusercontent.com,+.antspace.dev,+.claudepages.dev,+.claude.site'
    ] = dohGoogle;
    nameserverPolicy[
      '+.claude.new,+.claude.app,+.claude.dev,+.ant.dev,+.anthropic.team,+.claudeacademy.com,+.claudestudio.com,+.chatbotclaude.com,+.modelcontextprotocol.io'
    ] = dohGoogle;
    nameserverPolicy[
      'servd-anthropic-website.b-cdn.net,anthropic.com.cdn.cloudflare.net,anthropic.auth0.com,anthropic-com.ghost.io,challenges.cloudflare.com,embedded-dashboards.metronome.com,cdn.usefathom.com'
    ] = dohGoogle;
    nameserverPolicy[
      '+.hcaptcha.com,+.stripe.com,+.stripe.network,+.stripecdn.com,+.withpersona.com,+.frompersona.com,+.sift.com,+.siftscience.com'
    ] = dohGoogle;
    nameserverPolicy[
      '+.sentry.io,+.sentry-cdn.com,+.statsigapi.net,+.statsig.com,+.statsigcdn.com,+.featuregates.org,+.featureassets.org,+.prodregistryv2.org,+.growthbook.io,+.segment.com,+.segment.io'
    ] = dohGoogle;
    nameserverPolicy[
      '+.browser-intake-us5-datadoghq.com,+.datadog.pool.ntp.org,+.us5.datadoghq.com,browser-intake-us3-datadoghq.com,browser-intake-ap1-datadoghq.com,browser-intake-ap2-datadoghq.com,browser-intake-datadoghq.eu,browser-intake-ddog-gov.com'
    ] = dohGoogle;
    nameserverPolicy[
      '+.intercom.com,+.intercom.io,+.intercomcdn.com,+.intercomcdn.eu,+.intercom-sheets.com,+.intercom-reporting.com,+.intercom.help,+.intercomassets.com'
    ] = dohGoogle;

    // 2. Gemini / Antigravity / AI Studio / NotebookLM / Grok / ua5v.com -> 8.8.8.8 DoH
    nameserverPolicy[
      '+.antigravity.google,+.antigravity.goog,+.antigravity-unleash.goog,auth.cloud.goog,+.googleapis.com,+.clients6.google.com,+.clients.google.com,+.gemma.ai'
    ] = dohGoogle;
    nameserverPolicy[
      '+.gemini.google.com,+.gemini.google,gemini.gstatic.com,+.ai.studio,+.aistudio.google.com,ai.google.dev,makersuite.google.com,bard.google.com,+.deepmind.com,+.deepmind.google,+.generativeai.google'
    ] = dohGoogle;
    nameserverPolicy[
      '+.notebooklm.google.com,+.notebooklm.google,+.notebook.google.com,+.notebook.google,+.jules.google,+.jules.google.com,+.labs.google,+.labs.google.com,+.flow.google,+.flow.google.com,+.opal.google,+.opal.google.com,stitch.withgoogle.com'
    ] = dohGoogle;
    nameserverPolicy[
      '+.grok.com,+.x.ai,+.grok.x.com,+.grokbot.com,+.grokipedia.com,+.ua5v.com,+.pub.3gppnetwork.org'
    ] = dohGoogle;

    // 3. Muse / Meta AI 全家桶 -> 8.8.8.8 DoH
    nameserverPolicy[
      '+.muse.ai,+.meta.ai,+.metaaivm.com,+.metaaiusercontent.com,+.multimango.com,+.llama.com,+.atmeta.com,+.meta.com,+.facebook.com,+.fbcdn.net,+.cdninstagram.com,+.threads.net,+.threads.com'
    ] = dohGoogle;

    // 4. Apple Intelligence & Private Cloud Relay -> 1.0.0.1 DoH（配合 respect-rules 走 Apple AI 组）
    nameserverPolicy[
      '+.guzzoni.apple.com,guzzoni-apple-com.v.aaplimg.com,+.smoot.apple.com,+.apple-relay.apple.com,+.apple-relay.cloudflare.com,+.apple-relay.fastly-edge.com,+.apple-relay.akamaized.net,+.apple-relay.mask.apple-dns.net'
    ] = dohCf1001;
    nameserverPolicy[
      'cp4.cloudflare.com,cp10.cloudflare.com,apple-carry-relay.cloudflare.com,+.issuer.apple.com,+.ropes.apple.com,mask.icloud.com,mask-h2.icloud.com,mask-api.icloud.com,mask.apple-dns.net,mask-t.apple-dns.net,mask-api.fe.apple-dns.net,mask-api.fe2.apple-dns.net'
    ] = dohCf1001;
    nameserverPolicy[
      '+.app.apple.com,+.gateway.icloud.com,gspe1-ssl.ls.apple.com,gdmf.apple.com,gdmf-ados.apple.com,mesu.apple.com'
    ] = dohCf1001;

    // 5. ChatGPT 全家桶 -> 1.1.1.1 DoH（配合 respect-rules 走 ChatGPT 组）
    nameserverPolicy[
      '+.openai.com,+.chatgpt.com,+.chat.com,+.sora.com,+.oaistatic.com,+.oaiusercontent.com,+.crixet.com,+.chatgpt.site,+.openai.org,+.oaistatsig.com,+.openaimerge.com,+.chatgpt-staging.com,+.ai.com'
    ] = dohCf1111;
    nameserverPolicy[
      '+.openai.com.cdn.cloudflare.net,openaiassets.blob.core.windows.net,openai.qualtrics.com,o33249.ingest.sentry.io,o33249.ingest.us.sentry.io,+.browser-intake-datadoghq.com'
    ] = dohCf1111;
  }

  return {
    enable: true,
    ipv6: false,
    'prefer-h3': false,
    'respect-rules': true,
    'use-hosts': true,
    'enhanced-mode': 'fake-ip',
    'fake-ip-range': '198.18.0.1/16',
    'fake-ip-filter': [
      '*.lan',
      '*.local',
      'localhost.ptlogin2.qq.com',
      '+.cable.auth.com',
      'captive.apple.com',
      'ocsp.apple.com',
      'ocsp2.apple.com',
      'valid.apple.com',
      'crl.apple.com',
      'certs.apple.com',
      'stun.*.*.*',
      'stun.*.*',
      '+.stun.*',
      'time.*.com',
      'time.*.gov',
      'time.*.edu.cn',
      'time.*.apple.com',
      'ntp.*.com',
      '*.ntp.org.cn',
      'pool.ntp.org',
      '*.msftconnecttest.com',
      '*.msftncsi.com',
    ],
    'default-nameserver': ['223.5.5.5', '119.29.29.29'],
    'proxy-server-nameserver': ['https://223.5.5.5/dns-query', 'https://doh.pub/dns-query'],
    'direct-nameserver': ['https://223.5.5.5/dns-query', 'https://doh.pub/dns-query'],
    nameserver: ['https://223.5.5.5/dns-query', 'https://doh.pub/dns-query'],
    fallback: ['https://cloudflare-dns.com/dns-query', 'https://dns.google/dns-query'],
    'fallback-filter': {
      geoip: true,
      'geoip-code': 'CN',
      ipcidr: ['240.0.0.0/4', '0.0.0.0/32'],
    },
    'nameserver-policy': nameserverPolicy,
  };
}

/**
 * 主入口：生成 1:1 妙妙屋 / 白名单怼怼好宝贝扁平直达 Mihomo 配置
 */
function isIpLiteral(value) {
  const v = String(value).replace(/^\[|\]$/g, '');
  return /^\d{1,3}(\.\d{1,3}){3}$/.test(v) || (v.includes(':') && /^[0-9a-f:.]+$/i.test(v));
}

/**
 * 判断 hosts 键（精确 / +. / . / * 通配）是否命中给定的节点服务器域名集合（忽略大小写）。
 */
function hostPatternMatchesAny(rawPattern, domains) {
  const pattern = String(rawPattern).trim().toLowerCase();
  if (!pattern) return false;
  if (pattern.startsWith('+.')) {
    const suffix = pattern.slice(2);
    return domains.some((d) => d === suffix || d.endsWith(`.${suffix}`));
  }
  if (pattern.startsWith('.')) {
    const suffix = pattern.slice(1);
    return domains.some((d) => d !== suffix && d.endsWith(`.${suffix}`));
  }
  if (!pattern.includes('*')) return domains.includes(pattern);
  const patternParts = pattern.split('.');
  return domains.some((d) => {
    const parts = d.split('.');
    return parts.length === patternParts.length && patternParts.every((p, i) => p === '*' || p === parts[i]);
  });
}

/**
 * 从订阅 hosts 中只挑出指向节点服务器域名的条目，其余条目一律丢弃。
 */
function pickProxyServerHosts(rawHosts, proxies) {
  if (!rawHosts || typeof rawHosts !== 'object' || Array.isArray(rawHosts)) return {};
  const serverDomains = dedupe(
    (Array.isArray(proxies) ? proxies : [])
      .map((p) => (p && typeof p.server === 'string' ? p.server.trim().toLowerCase() : ''))
      .filter((server) => server.length > 0 && !isIpLiteral(server)),
  );
  if (serverDomains.length === 0) return {};
  const picked = {};
  for (const [pattern, value] of Object.entries(rawHosts)) {
    const hasValue = (typeof value === 'string' && value.length > 0) || (Array.isArray(value) && value.length > 0);
    if (hasValue && hostPatternMatchesAny(pattern, serverDomains)) {
      picked[pattern] = value;
    }
  }
  return picked;
}

function main(config) {
  const enabled = { ...ruleOptionsEnable };
  const proxies = prepareProxies(config, enabled);
  const allProxyNames = proxies.map((p) => p.name);

  const rawProviders =
    config['proxy-providers'] && typeof config['proxy-providers'] === 'object'
      ? config['proxy-providers']
      : null;
  const proxyProviderNames = rawProviders ? Object.keys(rawProviders) : [];
  const hasProvidersOnly = allProxyNames.length === 0 && proxyProviderNames.length > 0;

  if (allProxyNames.length === 0 && !hasProvidersOnly) {
    throw new Error('配置文件中未找到任何代理节点');
  }

  function makeSelectGroup(name, headList, icon) {
    const proxiesList = dedupe([...headList, ...allProxyNames]);
    const group = {
      name,
      type: 'select',
      icon,
      proxies: proxiesList.length > 0 ? proxiesList : ['DIRECT'],
    };
    if (hasProvidersOnly) {
      group.use = proxyProviderNames;
    }
    return group;
  }

  // 1. 构造扁平直达策略组：顶部「节点」+ 22 个业务组 + 自定义分流 + 底部「漏网之鱼」（无任何地区/测速套娃组）
  const extraProviders = {};
  const customEntries = buildCustomRouteEntries(allProxyNames, extraProviders);

  const mainGroup = {
    name: '节点',
    type: 'select',
    icon: `${iconBaseUrl}common/Airport.svg`,
    proxies: dedupe([...allProxyNames, 'DIRECT']),
    ...(hasProvidersOnly && { use: proxyProviderNames }),
  };

  const middleGroups = sortGroupsByOrder([
    ...serviceConfigs
      .filter((svc) => enabled[svc.name])
      .map((svc) => makeSelectGroup(svc.name, svc.head, svc.icon)),
    ...customEntries.map((entry) => makeSelectGroup(entry.name, entry.head, entry.icon)),
  ]);

  const finalGroup = makeSelectGroup('漏网之鱼', ['节点', 'DIRECT'], `${iconBaseUrl}common/Final.svg`);

  const proxyGroups = [mainGroup, ...middleGroups, finalGroup];

  // 2. 组装 1:1 妙妙屋白名单与防风控分流规则
  const policyOf = (name) => (enabled[name] ? name : '节点');
  const pClaude = policyOf('Claude');
  const pChatGPT = policyOf('ChatGPT');
  const pGemini = policyOf('Gemini & Agent');
  const pAppleAI = policyOf('Apple AI');
  const pApple = policyOf('Apple');
  const pGoogle = policyOf('Google');
  const pGitHub = policyOf('GitHub');
  const pTelegram = policyOf('Telegram');
  const pTwitter = policyOf('Twitter');
  const pMeta = policyOf('Meta');
  const pTikTok = policyOf('TikTok');
  const pPayPal = policyOf('PayPal');
  const pBybit = policyOf('Bybit');
  const pYouTube = policyOf('YouTube');
  const pMedia = policyOf('国外流媒体');
  const pMovie = policyOf('电影');
  const pBili = policyOf('哔哩哔哩');
  const pXhs = policyOf('小红书');
  const pDouyin = policyOf('抖音');
  const pGame = policyOf('游戏');
  const pSpeedtest = policyOf('speedtest');
  const pDownload = policyOf('下载选项');

  const rules = [
    // =======================================================
    // 1. 本机应用与 macOS 系统证书验签直连
    // =======================================================
    'PROCESS-PATH-REGEX,^/Applications/UURemote\\.app/,DIRECT',
    'PROCESS-NAME,UURemote,DIRECT',
    'PROCESS-PATH-REGEX,^/Applications/APTV\\.app/,DIRECT',
    'PROCESS-NAME,APTV,DIRECT',
    'PROCESS-NAME,trustd,DIRECT',
    'PROCESS-NAME,syspolicyd,DIRECT',
    'DOMAIN,ocsp.apple.com,DIRECT',
    'DOMAIN,ocsp2.apple.com,DIRECT',
    'DOMAIN,valid.apple.com,DIRECT',
    'DOMAIN,crl.apple.com,DIRECT',
    'DOMAIN,certs.apple.com,DIRECT',

    // =======================================================
    // 2. 本地局域网（全加 no-resolve，禁止触发本地解析）
    // =======================================================
    'IP-CIDR,192.168.0.0/16,DIRECT,no-resolve',
    'IP-CIDR,10.0.0.0/8,DIRECT,no-resolve',
    'IP-CIDR,172.16.0.0/12,DIRECT,no-resolve',
    'IP-CIDR,127.0.0.0/8,DIRECT,no-resolve',
    'IP-CIDR,100.64.0.0/10,DIRECT,no-resolve',
    'IP-CIDR,224.0.0.0/4,DIRECT,no-resolve',

    // 拦截 Antigravity / Gemini 桌面端与 CLI 向 play.googleapis.com 异常上传遥测日志
    'AND,((DOMAIN,play.googleapis.com),(PROCESS-PATH-REGEX,^/Applications/Antigravity\\.app/)),REJECT',
    'AND,((DOMAIN,play.googleapis.com),(PROCESS-PATH-REGEX,^/Applications/Gemini\\.app/)),REJECT',
    'AND,((DOMAIN,play.googleapis.com),(PROCESS-NAME,Antigravity)),REJECT',
    'AND,((DOMAIN,play.googleapis.com),(PROCESS-NAME,Gemini)),REJECT',
    'AND,((DOMAIN,play.googleapis.com),(PROCESS-NAME,language_server)),REJECT',
    'AND,((DOMAIN,play.googleapis.com),(PROCESS-NAME,antigravity)),REJECT',
    'AND,((DOMAIN,play.googleapis.com),(PROCESS-NAME,agy)),REJECT',

    // AI 加密 DoH 出口隔离（配合 dns.respect-rules: true）
    `IP-CIDR,8.8.8.8/32,${pClaude},no-resolve`,
    `IP-CIDR,8.8.4.4/32,${pClaude},no-resolve`,
    `DOMAIN-SUFFIX,dns.google,${pClaude}`,
    `DOMAIN-SUFFIX,cloudflare-dns.com,${pClaude}`,
    `IP-CIDR,1.1.1.1/32,${pChatGPT},no-resolve`,
    `IP-CIDR,1.0.0.1/32,${pAppleAI},no-resolve`,

    // 扫码通行密钥 (Passkey / WebAuthn caBLE)：苹果 cable.auth.com 强制直连，谷歌 ua5v.com 阻断 UDP 走代理
    'AND,((NETWORK,UDP),(DOMAIN-SUFFIX,ua5v.com)),REJECT',
    `DOMAIN-SUFFIX,ua5v.com,${pGoogle}`,
    'DOMAIN-SUFFIX,cable.auth.com,DIRECT',

    // =======================================================
    // 3. 金融与交易所高敏精准服务（置于通用遥测前防串组）
    // =======================================================
    `DOMAIN-SUFFIX,wise.com,${pPayPal}`,
    `DOMAIN-SUFFIX,braintree-api.com,${pPayPal}`,
    `DOMAIN-SUFFIX,hyperwallet.com,${pPayPal}`,
    `RULE-SET,PayPal,${pPayPal},no-resolve`,
    `DOMAIN-KEYWORD,bybit,${pBybit}`,
    `DOMAIN-SUFFIX,bytick.com,${pBybit}`,
    `DOMAIN-SUFFIX,bycsi.com,${pBybit}`,

    // =======================================================
    // 4. ChatGPT / Codex 专用分流
    // =======================================================
    `DOMAIN-SUFFIX,openai.com,${pChatGPT}`,
    `DOMAIN-SUFFIX,chatgpt.com,${pChatGPT}`,
    `DOMAIN-SUFFIX,chat.com,${pChatGPT}`,
    `DOMAIN-SUFFIX,sora.com,${pChatGPT}`,
    `DOMAIN-SUFFIX,oaistatic.com,${pChatGPT}`,
    `DOMAIN-SUFFIX,oaiusercontent.com,${pChatGPT}`,
    `DOMAIN-SUFFIX,crixet.com,${pChatGPT}`,
    `DOMAIN-SUFFIX,chatgpt.site,${pChatGPT}`,
    `DOMAIN-SUFFIX,openai.org,${pChatGPT}`,
    `DOMAIN-SUFFIX,oaistatsig.com,${pChatGPT}`,
    `DOMAIN-SUFFIX,openaimerge.com,${pChatGPT}`,
    `DOMAIN-SUFFIX,chatgpt-staging.com,${pChatGPT}`,
    `DOMAIN-SUFFIX,ai.com,${pChatGPT}`,
    `DOMAIN-SUFFIX,openai.com.cdn.cloudflare.net,${pChatGPT}`,
    `DOMAIN,openaiassets.blob.core.windows.net,${pChatGPT}`,
    `DOMAIN,openaicom.imgix.net,${pChatGPT}`,
    `DOMAIN,openaiapi-site.azureedge.net,${pChatGPT}`,
    `DOMAIN,production-openaicom-storage.azureedge.net,${pChatGPT}`,
    `DOMAIN,openaicomproductionae4b.blob.core.windows.net,${pChatGPT}`,
    `DOMAIN,openaicom-api-bdcpf8c6d2e9atf6.z01.azurefd.net,${pChatGPT}`,
    `DOMAIN-SUFFIX,webpubsub.azure.com,${pChatGPT}`,
    `DOMAIN-SUFFIX,client-api.arkoselabs.com,${pChatGPT}`,
    `DOMAIN,openai-api.arkoselabs.com,${pChatGPT}`,
    `DOMAIN-SUFFIX,chatgpt.livekit.cloud,${pChatGPT}`,
    `DOMAIN-SUFFIX,host.livekit.cloud,${pChatGPT}`,
    `DOMAIN-SUFFIX,turn.livekit.cloud,${pChatGPT}`,
    `AND,((DOMAIN-SUFFIX,browser-intake-datadoghq.com),(PROCESS-PATH-REGEX,^/Applications/Claude\\.app/)),${pClaude}`,
    `AND,((DOMAIN-SUFFIX,browser-intake-datadoghq.com),(PROCESS-NAME,Claude)),${pClaude}`,
    `AND,((DOMAIN-SUFFIX,browser-intake-datadoghq.com),(PROCESS-NAME,claude)),${pClaude}`,
    `DOMAIN,o33249.ingest.sentry.io,${pChatGPT}`,
    `DOMAIN,o33249.ingest.us.sentry.io,${pChatGPT}`,
    `DOMAIN-SUFFIX,browser-intake-datadoghq.com,${pChatGPT}`,
    `DOMAIN,openai.qualtrics.com,${pChatGPT}`,

    // =======================================================
    // 5. Claude / Claude Code 专用防风控分流
    // =======================================================
    'IP-CIDR6,2607:6bc0::/32,REJECT,no-resolve',
    'AND,((NETWORK,UDP),(DOMAIN-SUFFIX,anthropic.com)),REJECT',
    'AND,((NETWORK,UDP),(DOMAIN-SUFFIX,claude.ai)),REJECT',
    'AND,((NETWORK,UDP),(DOMAIN-SUFFIX,claude.com)),REJECT',
    'AND,((NETWORK,UDP),(DOMAIN-SUFFIX,clau.de)),REJECT',
    'AND,((NETWORK,UDP),(DOMAIN-SUFFIX,claude.app)),REJECT',
    'AND,((NETWORK,UDP),(DOMAIN-SUFFIX,claudeusercontent.com)),REJECT',
    'AND,((NETWORK,UDP),(DOMAIN-SUFFIX,claudemcpclient.com)),REJECT',
    'AND,((NETWORK,UDP),(DOMAIN-SUFFIX,claudemcpcontent.com)),REJECT',
    'AND,((NETWORK,UDP),(DOMAIN-SUFFIX,modelcontextprotocol.io)),REJECT',
    'AND,((NETWORK,UDP),(DOMAIN,challenges.cloudflare.com)),REJECT',
    'AND,((NETWORK,UDP),(DOMAIN-SUFFIX,hcaptcha.com)),REJECT',
    'AND,((NETWORK,UDP),(DOMAIN-SUFFIX,stripe.com)),REJECT',
    'AND,((NETWORK,UDP),(DOMAIN-SUFFIX,stripe.network)),REJECT',
    'AND,((NETWORK,UDP),(DOMAIN-SUFFIX,stripecdn.com)),REJECT',
    'AND,((NETWORK,UDP),(DOMAIN-SUFFIX,withpersona.com)),REJECT',
    'AND,((NETWORK,UDP),(DOMAIN-SUFFIX,sift.com)),REJECT',
    'AND,((NETWORK,UDP),(DOMAIN-SUFFIX,siftscience.com)),REJECT',
    'AND,((NETWORK,UDP),(IP-CIDR,160.79.104.0/21,no-resolve)),REJECT',
    'AND,((NETWORK,UDP),(IP-CIDR,153.61.224.0/22,no-resolve)),REJECT',
    'AND,((NETWORK,UDP),(IP-CIDR,153.61.208.0/20,no-resolve)),REJECT',
    `DOMAIN-SUFFIX,anthropic.com,${pClaude}`,
    `DOMAIN-SUFFIX,claude.ai,${pClaude}`,
    `DOMAIN-SUFFIX,claude.com,${pClaude}`,
    `DOMAIN-SUFFIX,clau.de,${pClaude}`,
    `DOMAIN-SUFFIX,claudemcpclient.com,${pClaude}`,
    `DOMAIN-SUFFIX,claudemcpcontent.com,${pClaude}`,
    `DOMAIN-SUFFIX,claudeusercontent.com,${pClaude}`,
    `DOMAIN-SUFFIX,antspace.dev,${pClaude}`,
    `DOMAIN-SUFFIX,claudepages.dev,${pClaude}`,
    `DOMAIN-SUFFIX,claude.site,${pClaude}`,
    `DOMAIN-SUFFIX,claude.new,${pClaude}`,
    `DOMAIN-SUFFIX,claude.app,${pClaude}`,
    `DOMAIN-SUFFIX,claude.dev,${pClaude}`,
    `DOMAIN-SUFFIX,ant.dev,${pClaude}`,
    `DOMAIN-SUFFIX,anthropic.team,${pClaude}`,
    `DOMAIN-SUFFIX,claudeacademy.com,${pClaude}`,
    `DOMAIN-SUFFIX,claudestudio.com,${pClaude}`,
    `DOMAIN-SUFFIX,chatbotclaude.com,${pClaude}`,
    `DOMAIN-SUFFIX,modelcontextprotocol.io,${pClaude}`,
    `DOMAIN,servd-anthropic-website.b-cdn.net,${pClaude}`,
    `DOMAIN,anthropic.com.cdn.cloudflare.net,${pClaude}`,
    `DOMAIN,anthropic.auth0.com,${pClaude}`,
    `DOMAIN,anthropic-com.ghost.io,${pClaude}`,
    `DOMAIN,challenges.cloudflare.com,${pClaude}`,
    `DOMAIN-SUFFIX,stripe.com,${pClaude}`,
    `DOMAIN-SUFFIX,stripe.network,${pClaude}`,
    `DOMAIN-SUFFIX,withpersona.com,${pClaude}`,
    `DOMAIN-SUFFIX,frompersona.com,${pClaude}`,
    `DOMAIN,maps.googleapis.com,${pClaude}`,
    `DOMAIN-SUFFIX,sentry.io,${pClaude}`,
    `DOMAIN-SUFFIX,sentry-cdn.com,${pClaude}`,
    `DOMAIN-SUFFIX,statsigapi.net,${pClaude}`,
    `DOMAIN-SUFFIX,statsig.com,${pClaude}`,
    `DOMAIN-SUFFIX,statsigcdn.com,${pClaude}`,
    `DOMAIN-SUFFIX,featuregates.org,${pClaude}`,
    `DOMAIN-SUFFIX,browser-intake-us5-datadoghq.com,${pClaude}`,
    `DOMAIN-SUFFIX,us5.datadoghq.com,${pClaude}`,
    `DOMAIN-SUFFIX,datadog.pool.ntp.org,${pClaude}`,
    `DOMAIN,browser-intake-us3-datadoghq.com,${pClaude}`,
    `DOMAIN,browser-intake-ap1-datadoghq.com,${pClaude}`,
    `DOMAIN,browser-intake-ap2-datadoghq.com,${pClaude}`,
    `DOMAIN,browser-intake-datadoghq.eu,${pClaude}`,
    `DOMAIN,browser-intake-ddog-gov.com,${pClaude}`,
    `DOMAIN-SUFFIX,growthbook.io,${pClaude}`,
    `DOMAIN-SUFFIX,segment.com,${pClaude}`,
    `DOMAIN-SUFFIX,segment.io,${pClaude}`,
    `DOMAIN-SUFFIX,intercom.com,${pClaude}`,
    `DOMAIN-SUFFIX,intercom.io,${pClaude}`,
    `DOMAIN-SUFFIX,intercomcdn.com,${pClaude}`,
    `DOMAIN-SUFFIX,intercomcdn.eu,${pClaude}`,
    `DOMAIN-SUFFIX,intercom-sheets.com,${pClaude}`,
    `DOMAIN-SUFFIX,intercom-reporting.com,${pClaude}`,
    `DOMAIN-SUFFIX,intercom.help,${pClaude}`,
    `DOMAIN-SUFFIX,intercomassets.com,${pClaude}`,
    `DOMAIN,cdn.usefathom.com,${pClaude}`,
    `DOMAIN-SUFFIX,hcaptcha.com,${pClaude}`,
    `DOMAIN-SUFFIX,stripecdn.com,${pClaude}`,
    `DOMAIN,embedded-dashboards.metronome.com,${pClaude}`,
    `DOMAIN-SUFFIX,sift.com,${pClaude}`,
    `DOMAIN-SUFFIX,siftscience.com,${pClaude}`,
    `DOMAIN-SUFFIX,featureassets.org,${pClaude}`,
    `DOMAIN-SUFFIX,prodregistryv2.org,${pClaude}`,
    `IP-CIDR,160.79.104.0/21,${pClaude},no-resolve`,
    `IP-CIDR,153.61.224.0/22,${pClaude},no-resolve`,
    `IP-CIDR,153.61.208.0/20,${pClaude},no-resolve`,
    `IP-ASN,399358,${pClaude},no-resolve`,

    // =======================================================
    // 6. WebRTC 防真实 IP 泄漏与 YouTube QUIC 抑制
    // =======================================================
    `DOMAIN-SUFFIX,stun.playstation.net,${pGame}`,
    `DOMAIN-SUFFIX,srv.nintendo.net,${pGame}`,
    `DOMAIN-SUFFIX,xboxlive.com,${pGame}`,
    ...(enabled['WebRTC 防泄漏与 YouTube 禁 QUIC']
      ? [
          'AND,((NETWORK,UDP),(DST-PORT,3478)),REJECT',
          'AND,((NETWORK,UDP),(DST-PORT,19302)),REJECT',
          'DOMAIN-KEYWORD,stun.,REJECT',
          'AND,((NETWORK,UDP),(DOMAIN-SUFFIX,googlevideo.com)),REJECT',
          'AND,((NETWORK,UDP),(DOMAIN-SUFFIX,youtube.com)),REJECT',
        ]
      : []),

    // Mac 官方 AI 桌面端、Helper 子进程与 CLI 兜底（位于局域网直连、QUIC 与 STUN 防护之后）
    `PROCESS-PATH-REGEX,^/Applications/Claude\\.app/,${pClaude}`,
    `PROCESS-NAME,Claude,${pClaude}`,
    `PROCESS-NAME,Claude Helper,${pClaude}`,
    `PROCESS-NAME,claude,${pClaude}`,
    `PROCESS-PATH-REGEX,^/Applications/Antigravity\\.app/,${pGemini}`,
    `PROCESS-PATH-REGEX,^/Applications/Gemini\\.app/,${pGemini}`,
    `PROCESS-PATH-REGEX,^/Applications/Grok Bot\\.app/,${pGemini}`,
    `PROCESS-NAME,Antigravity,${pGemini}`,
    `PROCESS-NAME,Antigravity Helper,${pGemini}`,
    `PROCESS-NAME,Antigravity Helper (Plugin),${pGemini}`,
    `PROCESS-NAME,Antigravity Helper (Renderer),${pGemini}`,
    `PROCESS-NAME,Antigravity Helper (GPU),${pGemini}`,
    `PROCESS-NAME,Gemini,${pGemini}`,
    `PROCESS-NAME,language_server,${pGemini}`,
    `PROCESS-NAME,antigravity,${pGemini}`,
    `PROCESS-NAME,agy,${pGemini}`,
    `PROCESS-NAME,Grok Bot,${pGemini}`,
    `PROCESS-PATH-REGEX,^/Applications/ChatGPT\\.app/,${pChatGPT}`,
    `PROCESS-NAME,ChatGPT,${pChatGPT}`,
    `PROCESS-NAME,codex,${pChatGPT}`,
    `PROCESS-PATH-REGEX,^/Applications/Muse\\.app/,${pMeta}`,
    `PROCESS-NAME,Muse,${pMeta}`,

    // =======================================================
    // 7. 自定义精准服务与社交平台
    // =======================================================
    `DOMAIN,lcdn-registration.apple.com,${pApple}`,
    `DOMAIN,lcdn-locator.apple.com,${pApple}`,
    'DOMAIN,suconfig.apple.com,DIRECT',
    `DOMAIN-SUFFIX,push.apple.com,${pApple}`,
    `DOMAIN-SUFFIX,telephony.goog,${pGoogle}`,
    `DOMAIN-SUFFIX,lens.l.google.com,${pGoogle}`,

    // Meta：Muse / Meta AI / Facebook / Instagram / WhatsApp / Threads
    `DOMAIN-SUFFIX,muse.ai,${pMeta}`,
    `DOMAIN-SUFFIX,metaaivm.com,${pMeta}`,
    `DOMAIN-SUFFIX,metaaiusercontent.com,${pMeta}`,
    `DOMAIN-SUFFIX,multimango.com,${pMeta}`,
    `DOMAIN-SUFFIX,llama.com,${pMeta}`,
    `DOMAIN-SUFFIX,atmeta.com,${pMeta}`,
    `DOMAIN-SUFFIX,meta.ai,${pMeta}`,
    `DOMAIN-SUFFIX,meta.com,${pMeta}`,
    `DOMAIN-SUFFIX,fb.com,${pMeta}`,
    `DOMAIN-SUFFIX,fb.me,${pMeta}`,
    `DOMAIN-SUFFIX,facebook.com,${pMeta}`,
    `DOMAIN-SUFFIX,fbcdn.net,${pMeta}`,
    `DOMAIN-SUFFIX,facebook.net,${pMeta}`,
    `DOMAIN-SUFFIX,messenger.com,${pMeta}`,
    `DOMAIN-SUFFIX,threads.net,${pMeta}`,
    `DOMAIN-SUFFIX,threads.com,${pMeta}`,
    `RULE-SET,Facebook,${pMeta},no-resolve`,
    `RULE-SET,Instagram,${pMeta},no-resolve`,
    `RULE-SET,Whatsapp,${pMeta},no-resolve`,
    `DOMAIN-KEYWORD,whatsapp,${pMeta}`,

    // 基础广告拦截与运营商防劫持（后台静默 REJECT，不占面板策略组）
    ...(enabled['基础广告与劫持拦截']
      ? [
          'RULE-SET,Reject_SKK,REJECT',
          'RULE-SET,Hijacking,REJECT,no-resolve',
        ]
      : []),

    // 防止未来 Anthropic / Claude 新域名被下方 AI_Extra / GlobalMedia 截胡
    `DOMAIN-KEYWORD,anthropic,${pClaude}`,
    `DOMAIN-KEYWORD,claude,${pClaude}`,

    // 抖音与小红书（拦截常见 HTTPDNS 逼 App 走标准域名分流）
    'IP-CIDR,203.107.1.0/24,REJECT,no-resolve',
    'AND,((IP-CIDR,119.29.29.29/32,no-resolve),(NETWORK,TCP)),REJECT',
    'DOMAIN-SUFFIX,httpdns.aliyuncs.com,REJECT',
    `DOMAIN,lng.xiaohongshu.com,${pXhs}`,
    `DOMAIN-SUFFIX,xhslink.com,${pXhs}`,
    `DOMAIN-SUFFIX,xhs.cn,${pXhs}`,
    `DOMAIN-SUFFIX,xiaohongshu.com.cn,${pXhs}`,
    `DOMAIN-SUFFIX,rednote.com,${pXhs}`,
    `DOMAIN-SUFFIX,douyin.com,${pDouyin}`,
    `RULE-SET,DouYin,${pDouyin},no-resolve`,
    `RULE-SET,XiaoHongShu,${pXhs},no-resolve`,

    // 京东直连
    'RULE-SET,JingDong,DIRECT,no-resolve',

    // Gemini / Antigravity / AI Studio / NotebookLM / Google AI Labs / Grok
    `DOMAIN-SUFFIX,antigravity.google,${pGemini}`,
    `DOMAIN-SUFFIX,antigravity.goog,${pGemini}`,
    `DOMAIN-SUFFIX,antigravity-unleash.goog,${pGemini}`,
    `DOMAIN,auth.cloud.goog,${pGemini}`,
    `DOMAIN,antigravity.googleapis.com,${pGemini}`,
    `DOMAIN,antigravity-pa.googleapis.com,${pGemini}`,
    `DOMAIN,daily-cloudcode-pa.googleapis.com,${pGemini}`,
    `DOMAIN,daily-cloudcode-pa.sandbox.googleapis.com,${pGemini}`,
    `DOMAIN-SUFFIX,cloudcode-pa.googleapis.com,${pGemini}`,
    `DOMAIN,jetski-webchannel.googleapis.com,${pGemini}`,
    `DOMAIN,cloudaicompanion.googleapis.com,${pGemini}`,
    `DOMAIN,aicode.googleapis.com,${pGemini}`,
    `DOMAIN,aida.googleapis.com,${pGemini}`,
    `DOMAIN-SUFFIX,ai.studio,${pGemini}`,
    `DOMAIN-SUFFIX,aistudio.google.com,${pGemini}`,
    `DOMAIN-SUFFIX,gemini.google,${pGemini}`,
    `DOMAIN-SUFFIX,gemini.google.com,${pGemini}`,
    `DOMAIN,gemini.gstatic.com,${pGemini}`,
    `DOMAIN,geminiweb-pa.clients6.google.com,${pGemini}`,
    `DOMAIN,geminiweb-pa.clients.google.com,${pGemini}`,
    `DOMAIN,robinfrontend-pa.googleapis.com,${pGemini}`,
    `DOMAIN,geller-pa.googleapis.com,${pGemini}`,
    `DOMAIN,alkalicore-pa.clients6.google.com,${pGemini}`,
    `DOMAIN,webchannel-alkalimakersuite-pa.clients6.google.com,${pGemini}`,
    `DOMAIN,appsgenaiserver-pa.clients6.google.com,${pGemini}`,
    `DOMAIN,appsgenaiserver-pa.clients.google.com,${pGemini}`,
    `DOMAIN,appsgenaiserver-pa.googleapis.com,${pGemini}`,
    `DOMAIN-SUFFIX,notebook.google,${pGemini}`,
    `DOMAIN-SUFFIX,notebook.google.com,${pGemini}`,
    `DOMAIN-SUFFIX,notebooklm.google,${pGemini}`,
    `DOMAIN-SUFFIX,notebooklm.google.com,${pGemini}`,
    `DOMAIN,notebooklm-pa.googleapis.com,${pGemini}`,
    `DOMAIN,notebooklm.googleapis.com,${pGemini}`,
    `DOMAIN,labstailwind.pa.googleapis.com,${pGemini}`,
    `DOMAIN-SUFFIX,jules.google,${pGemini}`,
    `DOMAIN-SUFFIX,jules.google.com,${pGemini}`,
    `DOMAIN-SUFFIX,labs.google,${pGemini}`,
    `DOMAIN-SUFFIX,labs.google.com,${pGemini}`,
    `DOMAIN-SUFFIX,flow.google,${pGemini}`,
    `DOMAIN-SUFFIX,flow.google.com,${pGemini}`,
    `DOMAIN,aisandbox-pa.googleapis.com,${pGemini}`,
    `DOMAIN-SUFFIX,opal.google,${pGemini}`,
    `DOMAIN-SUFFIX,opal.google.com,${pGemini}`,
    `DOMAIN,stitch.withgoogle.com,${pGemini}`,
    `DOMAIN-SUFFIX,gemma.ai,${pGemini}`,
    `DOMAIN-SUFFIX,grok.com,${pGemini}`,
    `DOMAIN-SUFFIX,x.ai,${pGemini}`,
    `DOMAIN-SUFFIX,grok.x.com,${pGemini}`,
    `DOMAIN-SUFFIX,grokbot.com,${pGemini}`,
    `DOMAIN-SUFFIX,grokipedia.com,${pGemini}`,
    `RULE-SET,Gemini,${pGemini},no-resolve`,

    // 苹果 AI / Apple Intelligence（独立策略组，与日常 Apple 直连解耦）
    `PROCESS-NAME,searchtoold,${pAppleAI}`,
    `DOMAIN-SUFFIX,guzzoni.apple.com,${pAppleAI}`,
    `DOMAIN,guzzoni-apple-com.v.aaplimg.com,${pAppleAI}`,
    `DOMAIN-SUFFIX,smoot.apple.com,${pAppleAI}`,
    `DOMAIN-SUFFIX,apple-relay.apple.com,${pAppleAI}`,
    `DOMAIN-SUFFIX,apple-relay.cloudflare.com,${pAppleAI}`,
    `DOMAIN-SUFFIX,apple-relay.fastly-edge.com,${pAppleAI}`,
    `DOMAIN-SUFFIX,apple-relay.akamaized.net,${pAppleAI}`,
    `DOMAIN-SUFFIX,apple-relay.mask.apple-dns.net,${pAppleAI}`,
    `DOMAIN,cp4.cloudflare.com,${pAppleAI}`,
    `DOMAIN,cp10.cloudflare.com,${pAppleAI}`,
    `DOMAIN,apple-carry-relay.cloudflare.com,${pAppleAI}`,
    `DOMAIN-SUFFIX,issuer.apple.com,${pAppleAI}`,
    `DOMAIN-SUFFIX,ropes.apple.com,${pAppleAI}`,
    `DOMAIN,mask.icloud.com,${pAppleAI}`,
    `DOMAIN,mask-h2.icloud.com,${pAppleAI}`,
    `DOMAIN,mask-api.icloud.com,${pAppleAI}`,
    `DOMAIN,mask.apple-dns.net,${pAppleAI}`,
    `DOMAIN,mask-t.apple-dns.net,${pAppleAI}`,
    `DOMAIN,mask-api.fe.apple-dns.net,${pAppleAI}`,
    `DOMAIN,mask-api.fe2.apple-dns.net,${pAppleAI}`,
    `DOMAIN-SUFFIX,app.apple.com,${pAppleAI}`,
    `DOMAIN,gspe1-ssl.ls.apple.com,${pAppleAI}`,
    `DOMAIN-SUFFIX,gateway.icloud.com,${pAppleAI}`,
    `DOMAIN,aapps.mzstatic.com,${pAppleAI}`,
    `DOMAIN-SUFFIX,gdmf.apple.com,${pAppleAI}`,
    `DOMAIN-SUFFIX,gdmf-ados.apple.com,${pAppleAI}`,
    `DOMAIN-SUFFIX,mesu.apple.com,${pAppleAI}`,
    `RULE-SET,AI_Extra,${pGemini}`,

    // 用户在托管选项中新增的自定义分流规则
    ...customEntries.flatMap((entry) => entry.rules),

    // 常见海外服务与开发
    `RULE-SET,Telegram,${pTelegram},no-resolve`,
    `RULE-SET,Twitter,${pTwitter},no-resolve`,
    `RULE-SET,YouTube,${pYouTube},no-resolve`,
    `RULE-SET,Google,${pGoogle},no-resolve`,
    `DOMAIN-SUFFIX,ttwstatic.com,${pTikTok}`,
    `DOMAIN-SUFFIX,bytefcdn-oversea.com,${pTikTok}`,
    `DOMAIN-SUFFIX,bytefcdn-ttpeu.com,${pTikTok}`,
    `DOMAIN-SUFFIX,byteicdn.com,${pTikTok}`,
    `DOMAIN-SUFFIX,ttlivecdn.com,${pTikTok}`,
    `DOMAIN-SUFFIX,ttoverseaus.net,${pTikTok}`,
    `DOMAIN-SUFFIX,sgsnssdk.com,${pTikTok}`,
    `RULE-SET,TikTok,${pTikTok},no-resolve`,
    `DOMAIN-SUFFIX,github.com,${pGitHub}`,
    `DOMAIN-SUFFIX,githubusercontent.com,${pGitHub}`,
    `RULE-SET,GitHub,${pGitHub},no-resolve`,
    `PROCESS-PATH-REGEX,^/Applications/Speedtest\\.app/,${pSpeedtest}`,
    `PROCESS-NAME,Speedtest,${pSpeedtest}`,
    `RULE-SET,Speedtest,${pSpeedtest},no-resolve`,

    // 电影与影音流媒体（BiliBili 置于 GlobalMedia 前）
    `RULE-SET,Emby,${pMovie},no-resolve`,
    `RULE-SET,Netflix,${pMedia},no-resolve`,
    `RULE-SET,Disney,${pMedia},no-resolve`,
    `RULE-SET,PrimeVideo,${pMedia},no-resolve`,
    `RULE-SET,Hulu,${pMedia},no-resolve`,
    `RULE-SET,HuluJP,${pMedia},no-resolve`,
    `RULE-SET,HBO,${pMedia},no-resolve`,
    `RULE-SET,Peacock,${pMedia},no-resolve`,
    `RULE-SET,ParamountPlus,${pMedia},no-resolve`,
    `RULE-SET,Spotify,${pMedia},no-resolve`,
    `RULE-SET,TIDAL,${pMedia},no-resolve`,
    `RULE-SET,BiliBili,${pBili},no-resolve`,
    `RULE-SET,GlobalMedia,${pMedia},no-resolve`,

    // 游戏统一分流（国内游戏下载 CDN 强制直连省流量）
    'RULE-SET,GameDownloadCN,DIRECT,no-resolve',
    `DOMAIN-SUFFIX,playdeltaforce.com,${pGame}`,
    `DOMAIN-SUFFIX,dgameglobal.com,${pGame}`,
    `DOMAIN-SUFFIX,levelinfinite.com,${pGame}`,
    `DOMAIN-SUFFIX,intlgame.com,${pGame}`,
    `DOMAIN-SUFFIX,playerinfinite.com,${pGame}`,
    `DOMAIN-SUFFIX,proximabeta.com,${pGame}`,
    `DOMAIN-SUFFIX,iegglobal.com,${pGame}`,
    `DOMAIN-SUFFIX,iegcom.com,${pGame}`,
    `DOMAIN-SUFFIX,gcloudsdk.com,${pGame}`,
    `DOMAIN-SUFFIX,amsoveasea.com,${pGame}`,
    `DOMAIN-SUFFIX,centauriglobal.com,${pGame}`,
    `DOMAIN-SUFFIX,anticheatexpert.com,${pGame}`,
    `DOMAIN-SUFFIX,supercell.com,${pGame}`,
    `DOMAIN-SUFFIX,supercellid.com,${pGame}`,
    `DOMAIN-SUFFIX,clashroyale.com,${pGame}`,
    `DOMAIN-SUFFIX,clashofclans.com,${pGame}`,
    `DOMAIN-SUFFIX,riotgames.com,${pGame}`,
    `DOMAIN-SUFFIX,riotcdn.net,${pGame}`,
    `DOMAIN-SUFFIX,pvp.net,${pGame}`,
    `DOMAIN-SUFFIX,leagueoflegends.com,${pGame}`,
    `RULE-SET,Roblox,${pGame},no-resolve`,
    `RULE-SET,Game,${pGame},no-resolve`,
    `IP-ASN,6507,${pGame},no-resolve`,

    // 苹果日常生态（默认直连，按需一键切区；Apple 智能已独立走 Apple AI）
    `DOMAIN-SUFFIX,swcdn.apple.com,${pApple}`,
    `DOMAIN-SUFFIX,swdist.apple.com,${pApple}`,
    `DOMAIN-SUFFIX,swdownload.apple.com,${pApple}`,
    `DOMAIN-SUFFIX,appldnld.apple.com,${pApple}`,
    `DOMAIN-SUFFIX,oscdn.apple.com,${pApple}`,
    `DOMAIN-SUFFIX,updates-http.cdn-apple.com,${pApple}`,
    `DOMAIN-SUFFIX,updates.cdn-apple.com,${pApple}`,
    `DOMAIN,iosapps.itunes.apple.com,${pApple}`,
    `DOMAIN,osxapps.itunes.apple.com,${pApple}`,
    `DOMAIN-SUFFIX,xp.apple.com,${pApple}`,
    `DOMAIN-SUFFIX,swscan.apple.com,${pApple}`,
    `DOMAIN-SUFFIX,configuration.apple.com,${pApple}`,
    `PROCESS-NAME,softwareupdated,${pApple}`,
    `PROCESS-NAME,softwareupdate_download_service,${pApple}`,
    `PROCESS-NAME,softwareupdate_notify_agent,${pApple}`,
    `PROCESS-NAME,cloudd,${pApple}`,
    `PROCESS-NAME,photolibraryd,${pApple}`,
    `PROCESS-NAME,Photos,${pApple}`,
    `PROCESS-NAME,cloudphotod,${pApple}`,
    `RULE-SET,iCloud,${pApple},no-resolve`,
    `RULE-SET,Apple,${pApple},no-resolve`,
    `RULE-SET,Download,${pDownload},no-resolve`,

    // =======================================================
    // 8. 中国大陆地址白名单（免解析直连；未命中一律落入「漏网之鱼」）
    // =======================================================
    'RULE-SET,Private,DIRECT',
    'RULE-SET,Domestic_SKK,DIRECT',
    'RULE-SET,Domestic_CDN_SKK,DIRECT',
    'RULE-SET,Direct,DIRECT',
    'RULE-SET,Domestic_IP_SKK,DIRECT,no-resolve',
    'RULE-SET,CNCidr,DIRECT,no-resolve',
    'RULE-SET,LanCidr,DIRECT,no-resolve',
    'GEOIP,LAN,DIRECT,no-resolve',
    'GEOIP,CN,DIRECT,no-resolve',
    'MATCH,漏网之鱼',
  ];

  // 只导出规则中实际引用到的 rule-providers
  const usedProviders = new Set();
  for (const r of rules) {
    if (!r.startsWith('RULE-SET,')) continue;
    const name = r.split(',')[1];
    if (name) usedProviders.add(name);
  }
  const ruleProviders = {};
  for (const key of usedProviders) {
    if (ALL_RULE_PROVIDERS[key]) {
      ruleProviders[key] = ALL_RULE_PROVIDERS[key];
    } else if (extraProviders[key]) {
      ruleProviders[key] = extraProviders[key];
    }
  }

  // 订阅自带的 hosts 只保留指向「节点服务器域名」的条目（与上游 Bettbox 行为一致），
  // 防止订阅借 hosts 把 github.com、anthropic.com 等任意域名劫持到自己的 IP。
  const hosts = {
    ...pickProxyServerHosts(config.hosts, proxies),
    'services.googleapis.cn': 'services.googleapis.com',
    'dns.alidns.com': ['223.5.5.5', '223.6.6.6', '2400:3200::1', '2400:3200:baba::1'],
    'doh.pub': ['120.53.53.53', '1.12.12.12', '2402:4e00:1::', '2402:4e00::'],
  };

  return {
    ...config,
    ipv6: false,
    'unified-delay': true,
    'tcp-concurrent': true,
    'find-process-mode': 'strict',
    'global-client-fingerprint': 'chrome',
    profile: {
      'store-selected': true,
      'store-fake-ip': true,
    },
    ntp: {
      enable: true,
      'write-to-system': false,
      server: 'ntp.aliyun.com',
      port: 123,
      interval: 360,
    },
    sniffer: {
      enable: true,
      'force-dns-mapping': true,
      'parse-pure-ip': true,
      'override-destination': false,
      sniff: {
        HTTP: { ports: ['80', '8080-8880'], 'override-destination': true },
        TLS: { ports: ['443', '8443'] },
        QUIC: { ports: ['443', '8443'] },
      },
      'skip-domain': ['Mijia Cloud', '+.push.apple.com', '+.cable.auth.com'],
    },
    dns: buildDnsConfig(enabled),
    hosts,
    proxies,
    'proxy-groups': proxyGroups,
    'rule-providers': ruleProviders,
    rules,
  };
}

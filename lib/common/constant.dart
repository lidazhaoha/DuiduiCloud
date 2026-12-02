import 'dart:math';
import 'dart:ui';

import 'package:collection/collection.dart';
import 'package:bett_box/common/common.dart';
import 'package:bett_box/enum/enum.dart';
import 'package:bett_box/models/models.dart';
import 'package:bett_box/state.dart';
import 'package:material_ui/material_ui.dart';

const appName = AppIdentity.displayName;
const appHelperService = WindowsHelperIdentity.serviceName;
const coreName = 'clash.meta';
const tunDeviceName = AppIdentity.tunDeviceName;
const browserUa =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/143.0.0.0 Safari/537.36';
const packageName = AppIdentity.packageId;
final unixSocketPath = '/tmp/DuiduiCloudSocket_${Random().nextInt(10000)}.sock';
const maxTextScale = 1.2;
const minTextScale = 0.8;
final baseInfoEdgeInsets = EdgeInsets.symmetric(
  vertical: 16.ap,
  horizontal: 16.ap,
);

final defaultTextScaleFactor =
    WidgetsBinding.instance.platformDispatcher.textScaleFactor;
const httpTimeoutDuration = Duration(milliseconds: 5000);
const defaultDelayTestConcurrency = 64;
const maxDelayTestConcurrency = 128;
const moreDuration = Duration(milliseconds: 100);
const animateDuration = Duration(milliseconds: 100);
const midDuration = Duration(milliseconds: 200);
const commonDuration = Duration(milliseconds: 300);
const defaultUpdateDuration = Duration(days: 1);
const mmdbFileName = 'geoip.metadb';
const asnFileName = 'ASN.mmdb';
const geoSiteFileName = 'GeoSite.dat';
const bundleMRSFileName = 'BundleMRS.7z';
const bundleMRSRawUrl =
    'https://raw.githubusercontent.com/appshubcc/bett-rules/meta/';
final double kHeaderHeight = system.isDesktop ? 40 : 0;
const profilesDirectoryName = 'profiles';
const localhost = '127.0.0.1';
const clashConfigKey = 'clash_config';
const configKey = 'config';
const customSidebarIconKey = 'custom_sidebar_icon';
const customDashboardTitleKey = 'custom_dashboard_title';
const lastManagedScriptVersionKey = 'last_managed_script_version';
const scriptCacheVersion = 1;
const restartAutoStartKey = 'restart_auto_start';
const double dialogCommonWidth = 300;
const repository = String.fromEnvironment(
  'APP_REPOSITORY',
  defaultValue: 'lidazhaoha/DuiduiCloud',
);
const ipInfoToken = String.fromEnvironment('IPINFO_TOKEN', defaultValue: '');
const defaultExternalControllerPort = 9090;
const maxMobileWidth = 600;
const maxLaptopWidth = 840;
double getFloatingBottomBarReserveHeight(BuildContext context) {
  if (globalState.isAndroidTV) return 0;
  final viewBottom = max(
    MediaQuery.viewPaddingOf(context).bottom,
    MediaQuery.paddingOf(context).bottom,
  );
  return 84.0 + (viewBottom > 12 ? viewBottom - 12 : 0);
}

double getFloatingBottomBarFABReserveHeight(BuildContext context) {
  if (globalState.isAndroidTV) return 0;
  final viewBottom = max(
    MediaQuery.viewPaddingOf(context).bottom,
    MediaQuery.paddingOf(context).bottom,
  );
  return 84.0 - min(viewBottom, 12.0);
}

const defaultTestUrl = 'https://www.gstatic.com/generate_204';

// Preset test URLs
const presetTestUrls = [
  'https://g.cn/generate_204',
  'https://www.gstatic.com/generate_204',
  'https://www.google.com/generate_204',
  'https://cp.cloudflare.com/generate_204',
  'https://www.apple.com/library/test/success.html',
];

// Preset NTP servers
const defaultNtpServer = 'ntp.aliyun.com';
const presetNtpServers = [
  'ntp.aliyun.com',
  'time.apple.com',
  'ntp.tencent.com',
  'time.windows.com',
  'time.cloudflare.com',
];

class CommonFilters {
  static final ImageFilter blur = ImageFilter.blur(
    sigmaX: 2,
    sigmaY: 2,
    tileMode: TileMode.mirror,
  );
}

final commonFilter = CommonFilters.blur;

const navigationItemListEquality = ListEquality<NavigationItem>();
const trackerInfoListEquality = ListEquality<TrackerInfo>();
const stringListEquality = ListEquality<String>();
const intListEquality = ListEquality<int>();
const logListEquality = ListEquality<Log>();
const groupListEquality = ListEquality<Group>();
const externalProviderListEquality = ListEquality<ExternalProvider>();
const packageListEquality = ListEquality<Package>();
const hotKeyActionListEquality = ListEquality<HotKeyAction>();
const stringAndStringMapEquality = MapEquality<String, String>();
const stringAndStringMapEntryIterableEquality =
    IterableEquality<MapEntry<String, String>>();
const delayMapEquality = MapEquality<String, Map<String, int?>>();
const stringSetEquality = SetEquality<String>();
const keyboardModifierListEquality = SetEquality<KeyboardModifier>();

const viewModeColumnsMap = {
  ViewMode.mobile: [2, 1],
  ViewMode.laptop: [3, 2],
  ViewMode.desktop: [4, 3],
};

const proxiesListStoreKey = PageStorageKey<String>('proxies_list');
const toolsStoreKey = PageStorageKey<String>('tools');
const profilesStoreKey = PageStorageKey<String>('profiles');

// 怼怼云专属配色：樱花莓果粉 × 薄荷碧波青（源自测速机器人与节点连接中心）
const defaultPrimaryColor = 0xFFFF5C8A;

const maxLength = 1024;
const maxLogLength = 1024;

const defaultPrimaryColors = [
  defaultPrimaryColor, // 樱花莓果粉（怼怼云默认主色）
  0xFFFF477E, // 极速玫红（测速峰值色）
  0xFF14B8A6, // 薄荷碧青（美少女耳机 / SS 协议色）
  0xFF67C2CF, // 延迟天青（测速延迟主色）
  0xFF3B82F6, // 协议冰蓝（VLESS 协议色）
  0xFF8B5CF6, // 轻奢紫罗兰（AnyTLS 协议色）
  0xFF10B981, // 翡翠青绿（Trojan 协议色）
  0xFFF59E0B, // 暖阳琥珀（Hy2 协议色）
  0xFF1E293B, // 静谧石板灰
  0xFF00897B, // 经典深青
  0xFF795548, // 暖意焦糖咖
];

const legacyPrimaryColors = [
  0xFF1E293B,
  0xFF1976D2,
  0xFF00897B,
  0xFFE91E63,
  0xFF7B1FA2,
  0xFFD97706,
  0xFF334155,
];

const scriptTemplate = '''
const main = (config) => {
  return config;
}''';

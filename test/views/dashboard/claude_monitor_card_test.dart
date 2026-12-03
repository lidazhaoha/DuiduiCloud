import 'dart:io';

import 'package:bett_box/common/common.dart';
import 'package:bett_box/common/theme.dart';
import 'package:bett_box/l10n/l10n.dart';
import 'package:bett_box/models/models.dart';
import 'package:bett_box/providers/providers.dart';
import 'package:bett_box/state.dart';
import 'package:bett_box/views/dashboard/widgets/claude_monitor_card.dart';
import 'package:bett_box/views/dashboard/widgets/cockpit_bus.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// 记录体检卡创建的每个 HttpClient：请求了哪些 URL、配置了怎样的代理选择函数。
/// 所有请求都立即失败，不会真正联网。
class _HttpSpy extends HttpOverrides {
  final List<Uri> urls = [];
  final List<String Function(Uri)> findProxies = [];
  int clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    return _SpyClient(this);
  }
}

class _SpyClient implements HttpClient {
  _SpyClient(this.spy);

  final _HttpSpy spy;

  @override
  Duration? connectionTimeout;

  @override
  set findProxy(String Function(Uri url)? f) {
    if (f != null) spy.findProxies.add(f);
  }

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) {
    spy.urls.add(url);
    return Future.error(const SocketException('blocked in test'));
  }

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.isSetter) return null;
    return super.noSuchMethod(invocation);
  }
}

const _testMixedPort = 17890;

void main() {
  // 全局常驻单例：在泄漏追踪开始前初始化（与 flutter_test_config.dart 的做法一致）
  CockpitBus.claudeExitIp.value;

  late _HttpSpy spy;

  setUp(() {
    spy = _HttpSpy();
    HttpOverrides.global = spy;
    globalState.appState = AppState(
      brightness: Brightness.dark,
      version: 0,
      viewSize: Size.zero,
      requests: FixedList(maxLength),
      logs: FixedList(maxLogLength),
      traffics: FixedList(30),
      totalTraffic: Traffic(),
      systemUiOverlayStyle: const SystemUiOverlayStyle(),
    );
    globalState.config = Config(
      themeProps: defaultThemeProps,
      patchClashConfig: const ClashConfig(mixedPort: _testMixedPort),
    );
  });

  tearDown(() {
    HttpOverrides.global = null;
  });

  Widget buildApp() {
    return ProviderScope(
      child: MaterialApp(
        localizationsDelegates: const [AppLocalizations.delegate],
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.pink,
            brightness: Brightness.dark,
          ),
        ),
        home: Builder(
          builder: (context) {
            globalState.measure = Measure.of(context, 1);
            globalState.theme = CommonTheme.of(context, 1);
            return const Scaffold(
              body: SingleChildScrollView(child: ClaudeMonitorCard()),
            );
          },
        ),
      ),
    );
  }

  InkWell checkButton(WidgetTester tester) => tester.widget<InkWell>(
    find
        .ancestor(of: find.text('一键体检'), matching: find.byType(InkWell))
        .first,
  );

  ProviderContainer containerOf(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(ClaudeMonitorCard)));

  testWidgets('代理关闭时：体检按钮不可点，且不发起任何网络请求', (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pump(const Duration(seconds: 2));

    expect(checkButton(tester).onTap, isNull);
    expect(find.textContaining('代理关闭时不会发起检测'), findsOneWidget);

    await tester.tap(find.text('一键体检'), warnIfMissed: false);
    await tester.pump(const Duration(seconds: 2));

    expect(spy.clients, 0, reason: '不应创建任何 HttpClient');
    expect(spy.urls, isEmpty, reason: '不应向任何地址发起请求');
  });

  testWidgets('代理开启后：自动体检，且所有请求强制走本地代理端口', (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pump();
    expect(checkButton(tester).onTap, isNull);

    // 模拟内核启动
    containerOf(tester).read(runTimeProvider.notifier).value = 1;
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 2));

    expect(
      spy.urls.map((u) => u.toString()),
      containsAll([
        'https://claude.ai/cdn-cgi/trace',
        'https://www.anthropic.com/cdn-cgi/trace',
        'https://1.1.1.1/cdn-cgi/trace',
      ]),
      reason: '内核启动后应自动体检',
    );
    expect(spy.findProxies, isNotEmpty);

    // 体检结束后按钮恢复可点
    await tester.pump(const Duration(seconds: 1));
    expect(checkButton(tester).onTap, isNotNull);

    // 模拟内核停止：已创建的客户端仍必须走代理端口，绝不能回退 DIRECT
    containerOf(tester).read(runTimeProvider.notifier).value = null;
    await tester.pump(const Duration(seconds: 1));
    for (final findProxy in spy.findProxies) {
      for (final url in spy.urls) {
        expect(findProxy(url), 'PROXY localhost:$_testMixedPort');
      }
    }

    // 内核停止后按钮再次禁用，点击不会产生新请求
    expect(checkButton(tester).onTap, isNull);
    final before = spy.urls.length;
    await tester.tap(find.text('一键体检'), warnIfMissed: false);
    await tester.pump(const Duration(seconds: 2));
    expect(spy.urls.length, before);
  });
}

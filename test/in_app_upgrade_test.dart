import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:in_app_upgrade/in_app_upgrade.dart';

const _found = '{"results":[{"version":"1.15.0","trackId":1,"minimumOsVersion":"16.0",'
    '"trackViewUrl":"https://apps.apple.com/us/app/example/id1?uo=4"}]}';
const _notFound = '{"results":[]}';

const _channel = MethodChannel('com.mmeett.in_app_upgrade');

void main() {
  final messenger = TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(_channel, null);
  });

  test('openStore 把商店链接交给原生，返回能否打开', () async {
    const release = StoreRelease(id: '1.15.0', storeUrl: 'https://apps.apple.com/app/id1');
    for (final opened in [true, false]) {
      late MethodCall received;
      messenger.setMockMethodCallHandler(_channel, (call) async {
        received = call;
        return opened;
      });
      expect(
        await const InAppUpgrade(packageName: 'com.example.app').openStore(release),
        opened,
      );
      expect(received.method, 'openStore');
      expect(received.arguments, release.storeUrl);
    }
  });

  test('installSource 按原生返回的名字解析', () async {
    for (final source in InstallSource.values) {
      messenger.setMockMethodCallHandler(
        _channel,
        (call) async => call.method == 'installSource' ? source.name : null,
      );
      expect(await const InAppUpgrade(packageName: 'com.example.app').installSource(), source);
    }
  });

  group('iOS', () {
    setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.iOS);

    /// [reply] 按国家码给出接口响应。
    Future<StoreRelease?> check(
      http.Response Function(String country) reply, {
      bool isNewer = true,
      List<String> fallback = const ['us'],
    }) =>
        http.runWithClient(
          () => InAppUpgrade(packageName: 'com.example.app', iosFallbackCountries: fallback)
              .checkUpdate(isNewerOnIos: (_) => isNewer),
          () => MockClient((request) async => reply(request.url.queryParameters['country']!)),
        );

    test('主项目判断为新时返回商店版本，否则返回 null', () async {
      final release = await check((_) => http.Response(_found, 200));
      expect(release?.id, '1.15.0');
      expect(release?.storeUrl, 'https://apps.apple.com/app/id1');
      expect(release?.minimumOsVersion, '16.0');
      expect(await check((_) => http.Response(_found, 200), isNewer: false), isNull);
    });

    test('没上架或地区没有 App Store（400）时换下一个地区', () async {
      final release = await check(
        (country) => switch (country) {
          'jp' => http.Response(_found, 200),
          'cu' => http.Response('', 400),
          _ => http.Response(_notFound, 200),
        },
        fallback: const ['cu', 'jp'],
      );
      expect(release?.id, '1.15.0');
    });

    test('都没有上架时返回 null', () async {
      expect(await check((_) => http.Response(_notFound, 200)), isNull);
    });

    test('接口报错时抛异常', () async {
      await expectLater(
        check((_) => http.Response('', 500)),
        throwsA(isA<http.ClientException>()),
      );
    });
  });

  group('Android', () {
    setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.android);

    Future<StoreRelease?> check(Future<Object?> Function(MethodCall call) reply) {
      messenger.setMockMethodCallHandler(_channel, reply);
      return const InAppUpgrade(packageName: 'com.example.app')
          .checkUpdate(isNewerOnIos: (_) => fail('Android 不应调用 isNewerOnIos'));
    }

    test('有更新时返回内部版本号和 Google Play 链接', () async {
      final release = await check((call) async => call.method == 'checkUpdate' ? 400 : null);
      expect(release?.id, '400');
      expect(release?.storeUrl, 'https://play.google.com/store/apps/details?id=com.example.app');
    });

    test('没有更新时返回 null', () async {
      expect(await check((_) async => null), isNull);
    });

    test('查询失败时抛异常', () async {
      await expectLater(
        check((_) async => throw PlatformException(code: 'PLAY_UPDATE_FAILED')),
        throwsA(isA<PlatformException>()),
      );
    });
  });
}

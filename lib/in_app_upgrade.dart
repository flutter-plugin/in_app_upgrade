import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

/// 商店里的一个版本。
class StoreRelease {
  const StoreRelease({required this.id, required this.storeUrl, this.minimumOsVersion});

  /// iOS 是版本号（如 `1.15.0`），Android 是 versionCode（如 `358`）。
  final String id;

  /// 商店页面链接。
  final String storeUrl;

  /// 要求的最低系统版本，仅 iOS 有值；Android 由 Google Play 自己判断。
  final String? minimumOsVersion;
}

/// 当前 App 是从哪里安装的。
enum InstallSource {
  appStore,
  testFlight,
  googlePlay,

  /// 其他来源：Xcode / adb 直接安装、Ad Hoc、企业包、模拟器、下载的 APK、其他应用市场。
  other,
}

/// 查商店里的新版本、打开商店页面。什么时候查、怎么比较版本、怎么提示都由 App 决定。
class InAppUpgrade {
  const InAppUpgrade({required this.packageName, this.iosFallbackCountries = const ['us']});

  /// 已上架的包名：iOS 是 bundle id，Android 是 applicationId。
  final String packageName;

  /// iOS 先按手机地区查，没有上架再依次查这些地区。
  final List<String> iosFallbackCountries;

  static const _channel = MethodChannel('com.mmeett.in_app_upgrade');

  /// 有新版本返回它，没有返回 null，查询失败（断网、超时等）抛异常。
  ///
  /// 苹果只告诉我们商店里的版本，算不算新由 [isNewerOnIos] 决定；
  /// Android 由 Google Play 直接判断，不会调用它。
  Future<StoreRelease?> checkUpdate({
    required bool Function(StoreRelease release) isNewerOnIos,
  }) async {
    if (defaultTargetPlatform == TargetPlatform.android) return _checkGooglePlay();

    final release = await _findInAppStore();
    if (release == null || !isNewerOnIos(release)) return null;
    return release;
  }

  /// 打开商店页面，打不开返回 false。
  Future<bool> openStore(StoreRelease release) async =>
      await _channel.invokeMethod<bool>('openStore', release.storeUrl) ?? false;

  /// 当前 App 的安装来源。Google Play 的内部测试、公开测试也是 [InstallSource.googlePlay]。
  Future<InstallSource> installSource() async =>
      InstallSource.values.byName((await _channel.invokeMethod<String>('installSource'))!);

  Future<StoreRelease?> _checkGooglePlay() async {
    final versionCode =
        await _channel.invokeMethod<int>('checkUpdate').timeout(const Duration(seconds: 10));
    if (versionCode == null) return null;
    return StoreRelease(
      id: '$versionCode',
      storeUrl: 'https://play.google.com/store/apps/details?id=$packageName',
    );
  }

  Future<StoreRelease?> _findInAppStore() async {
    final region = PlatformDispatcher.instance.locale.countryCode;
    for (final country in [if (region != null) region, ...iosFallbackCountries]) {
      final uri = Uri.https('itunes.apple.com', '/lookup', {
        'bundleId': packageName,
        'country': country,
        // 接口响应会被缓存十几个小时，加时间戳绕开。
        't': '${DateTime.now().millisecondsSinceEpoch}',
      });
      final response = await http.get(uri).timeout(const Duration(seconds: 10));
      // 没有 App Store 的地区返回 400，换下一个地区查。
      if (response.statusCode == 400) continue;
      if (response.statusCode != 200) {
        throw http.ClientException('App Store returned ${response.statusCode}', uri);
      }
      final results = jsonDecode(response.body)['results'] as List;
      if (results.isEmpty) continue;
      return StoreRelease(
        id: results.first['version'] as String,
        // 不用接口给的 trackViewUrl：它带地区，和用户的 App Store 账号地区可能不一致。
        storeUrl: 'https://apps.apple.com/app/id${results.first['trackId'] as int}',
        minimumOsVersion: results.first['minimumOsVersion'] as String?,
      );
    }
    return null;
  }
}

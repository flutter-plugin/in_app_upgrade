# in_app_upgrade

Flutter 插件，iOS 和 Android 共用一套接口：

| 方法 | 作用 |
| --- | --- |
| `checkUpdate()` | 查 App Store / Google Play 有没有新版本 |
| `openStore()` | 打开商店页面 |
| `installSource()` | 判断当前 App 是从哪里安装的 |

只负责查询和跳转，**不弹任何界面**。什么时候查、怎么比较版本、怎么提示，都由 App 决定。

## 环境要求

| | 要求 |
| --- | --- |
| iOS | 13.0 及以上 |
| Android | 5.0（API 21）及以上；手机没有 Google Play 时 App 照常运行，只是查不到更新 |
| Kotlin | 1.9 及以上，建议 2.0 以上 |
| Flutter | 3.24 及以上，目前只在 3.44.9 上编译过 |

手机系统的实际下限还受 App 所用的 Flutter 版本限制。

Kotlin 版本看 App 的 `android/settings.gradle`（或 `settings.gradle.kts`）里 `org.jetbrains.kotlin.android`
的版本号。较早创建的 Flutter 项目可能还是 1.8，会编译失败，需要先升级。

## 接入

在 App 的 `pubspec.yaml` 里添加：

```yaml
dependencies:
  in_app_upgrade:
    git:
      url: https://github.com/flutter-plugin/in_app_upgrade.git
      ref: v0.1.0
```

仓库是公开的，拉取不需要登录。满足上面的环境要求就不需要其他配置。

包里有原生代码，接入或升级后要**完整重新编译**，热重载不生效。

## 快速开始

下面的例子可以直接复制，把包名换成自己的。它用到 `package_info_plus` 和 `device_info_plus`，
由 App 自己引入，这个包不依赖它们。

```dart
import 'dart:io';
import 'dart:math';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:in_app_upgrade/in_app_upgrade.dart';
import 'package:package_info_plus/package_info_plus.dart';

const upgrade = InAppUpgrade(packageName: 'com.example.app');

/// 有新版本返回它，没有或不需要提示返回 null，查询失败抛异常。
Future<StoreRelease?> findUpdate() async {
  final info = await PackageInfo.fromPlatform();
  if (info.packageName != upgrade.packageName) return null; // dev 包
  if (await upgrade.installSource() == InstallSource.testFlight) return null;

  var iosVersion = '0';
  if (Platform.isIOS) iosVersion = (await DeviceInfoPlugin().iosInfo).systemVersion;

  return upgrade.checkUpdate(
    isNewerOnIos: (release) =>
        isNewer(release.id, info.version) &&
        !isNewer(release.minimumOsVersion ?? '0', iosVersion), // 系统太旧，装不了
  );
}

/// 版本 [a] 是否高于 [b]：逐段比数字，缺的段当 0。
bool isNewer(String a, String b) {
  final left = a.split('.').map(int.parse).toList();
  final right = b.split('.').map(int.parse).toList();
  for (var i = 0; i < max(left.length, right.length); i++) {
    final l = i < left.length ? left[i] : 0;
    final r = i < right.length ? right[i] : 0;
    if (l != r) return l > r;
  }
  return false;
}
```

调用：

```dart
try {
  final release = await findUpdate();
  if (release != null) {
    // 有新版本：显示提示，用户点击后跳商店
    await upgrade.openStore(release);
  }
} catch (error) {
  // 查询失败，不知道有没有新版本，建议沿用上次的结果
}
```

## 接口

### `InAppUpgrade`

| 参数 | 说明 |
| --- | --- |
| `packageName` | 已上架的包名：iOS 是 bundle id，Android 是 applicationId；两端不同时按平台分别传 |
| `iosFallbackCountries` | iOS 先查手机地区，没有上架再依次查这些地区，默认 `['us']` |

#### 常用地区代码

`iosFallbackCountries` 填两位地区代码（ISO 3166-1），大小写都可以：

| 地区 | 代码 | 地区 | 代码 |
| --- | --- | --- | --- |
| 美国 | `us` | 新加坡 | `sg` |
| 中国大陆 | `cn` | 英国 | `gb` |
| 日本 | `jp` | 加拿大 | `ca` |
| 香港 | `hk` | 澳大利亚 | `au` |
| 台湾 | `tw` | 德国 | `de` |
| 韩国 | `kr` | 法国 | `fr` |

```dart
const upgrade = InAppUpgrade(
  packageName: 'com.example.app',
  iosFallbackCountries: ['us', 'cn', 'jp'],
);
```

- **按顺序查，查到就停**，把一定上架的地区放在最前面。App 在美国区上架时，用默认值就够了。
- **不用列太多**：每个地区是一次请求，都没有上架时会全部查一遍。

### `checkUpdate({required isNewerOnIos})`

| 结果 | 含义 |
| --- | --- |
| `StoreRelease` | 有新版本 |
| `null` | 没有新版本，或 iOS 上查过的地区都没有上架 |
| 抛异常 | 断网、超时、接口报错，Android 手机没有 Google Play，或 Android 包不是从 Google Play 安装的 |

- **`isNewerOnIos` 只在 iOS 上调用**。苹果只给出商店里的版本，算不算新由 App 判断；Android 由
  Google Play 直接回答有没有更新。
- **捕获要写 `catch (error)`**，不要写 `on Exception catch`。接口返回格式变了时抛的是 `TypeError`，
  它不属于 `Exception`。
- **超时是 10 秒**。iOS 每个地区单独计时，默认最多查两个地区，最长约 20 秒，不要让界面等它。

### `StoreRelease`

| 字段 | iOS | Android |
| --- | --- | --- |
| `id` | 版本号，如 `1.15.0` | 内部版本号，如 `358` |
| `storeUrl` | App Store 链接，不带地区 | Google Play 链接 |
| `minimumOsVersion` | 要求的最低系统版本，如 `16.0` | 空，由 Google Play 判断 |

Google Play 不提供 `1.15.0` 这样的版本号，两端要显示一致时，提示里不要带版本号。

### `openStore(release)`

打开了返回 `true`，打不开返回 `false`。Android 指定用 Google Play 打开，不会跳到浏览器，手机没装时返回 `false`。

### `installSource()`

| 返回值 | 含义 |
| --- | --- |
| `appStore` | App Store |
| `testFlight` | TestFlight |
| `googlePlay` | Google Play，**包括内部测试和公开测试**，系统不区分 |
| `other` | Xcode / adb 直接安装、Ad Hoc、企业包、模拟器、下载的 APK、其他应用市场 |

## 需要 App 自己处理

- **测试包**：dev 包、TestFlight 包和商店版本对不上，不要查询。
- **系统太旧（iOS）**：要比较 `minimumOsVersion`，否则用户会看到提示却装不了。
- **版本比较（iOS）**：不要直接比较字符串，否则 `1.9.0` 会大于 `1.10.0`。版本号可能只有两段，如 `1.15`。
  示例里的 `isNewer` 只支持纯数字，`1.15.0-beta` 这样带后缀的会抛异常，需要的话自己换成别的比较方法。
- **查询频率**：包里不限制，每次调用都会真的查一次。建议冷启动查一次，回到前台时隔一段时间再查。
- **保存结果**：包里不存任何数据。要断网时也能提示，需要 App 自己存下 `id` 和 `storeUrl`，用之前再和已安装的版本比一次。

## 常见问题

**Android 一直查询失败**

Google Play 只回答从它那里安装的包。用 `flutter run` 或 APK 直接安装的包，查询失败是正常的。

**iOS 刚发布新版本，却查不到**

苹果的查询接口可能比商店晚几个小时更新，过后会恢复正常。

**报 `MissingPluginException`**

原生代码没有编译进去。停掉 App 完整重新编译；iOS 用 CocoaPods 的，先在 `ios` 目录执行 `pod install`。

**编译 Android 时警告插件用了 Kotlin Gradle Plugin**

Flutter 是按文字扫描 `build.gradle` 判断的。这个包已经按情况决定是否应用该插件，目前不影响编译。

## 实现方式

| | iOS | Android |
| --- | --- | --- |
| 查询 | Dart 请求 `itunes.apple.com/lookup` | 谷歌官方 Play Core，只查询，不弹更新界面 |
| 打开商店 | `UIApplication.open` | 指定包名的 `Intent` |
| 安装来源 | 描述文件和收据文件名 | `PackageManager` 的安装来源 |

除了 iOS 查询，其余都走 MethodChannel，通道名 `com.mmeett.in_app_upgrade`：

| 方法 | 平台 | 参数 | 返回 |
| --- | --- | --- | --- |
| `checkUpdate` | Android | 无 | 新版本的 versionCode，没有更新返回 `null`，失败报 `PLAY_UPDATE_FAILED` |
| `openStore` | 两端 | 商店链接 | 是否打开 |
| `installSource` | 两端 | 无 | `InstallSource` 的名字，如 `testFlight` |

通道名、方法名和返回值没有编译检查，改动时 Dart、Swift、Kotlin 要一起改。

## 开发

```
lib/in_app_upgrade.dart      # 全部 Dart 代码
ios/in_app_upgrade/Sources/  # Swift，CocoaPods 和 Swift Package Manager 共用
android/src/main/kotlin/     # Kotlin
test/                        # 单测
example/                     # 调试页
```

仓库的本地目录名必须是 `in_app_upgrade`，否则 iOS 示例会编译失败。

提交前运行：

```bash
flutter analyze
flutter test
```

### 本地联调

在 App 根目录建 `pubspec_overrides.yaml`，**不要提交**：

```yaml
dependency_overrides:
  in_app_upgrade:
    path: ../in_app_upgrade
```

### 真实验证

- **iOS**：在 `example` 目录执行 `flutter run`。默认查苹果的 Pages，不比较版本，查到就算新。跳商店要用真机，
  首次运行先在 Xcode 里选签名团队，选完不要把团队 ID 提交上去。
- **Android**：示例包没有上架，固定查询失败。要用正式包名，通过 Google Play 内部应用分享验证：
  1. 用分享链接安装低版本。
  2. 上传一个 versionCode 更高的包。
  3. 在手机上点开新包的分享链接，**但不要安装**。
  4. 回到桌面打开 App，这时才能查到更新。

### 发布新版本

1. 修改 `pubspec.yaml` 和 `ios/in_app_upgrade.podspec` 里的版本号，两处保持一致。
2. 提交后打标签，如 `v0.2.0`，并推送标签。
3. 在 App 里把 `ref` 改成新标签，重新执行 `flutter pub get`。

## 开源协议

[MIT](LICENSE)

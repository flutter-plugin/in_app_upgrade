import Flutter
import UIKit

/// 打开 App Store 页面、判断安装来源。查询新版本在 Dart 端完成，不经过这里。
///
/// 通道名、方法名与 `lib/in_app_upgrade.dart` 约定一致，改动要一起改。
public class InAppUpgradePlugin: NSObject, FlutterPlugin {
  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "com.mmeett.in_app_upgrade", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(InAppUpgradePlugin(), channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "openStore": openStore(call.arguments as? String, result: result)
    case "installSource": result(installSource())
    default: result(FlutterMethodNotImplemented)
    }
  }

  private func openStore(_ storeUrl: String?, result: @escaping FlutterResult) {
    guard let storeUrl, let url = URL(string: storeUrl) else {
      result(false)
      return
    }
    UIApplication.shared.open(url, options: [:]) { opened in result(opened) }
  }

  /// 返回值与 Dart 的 `InstallSource` 同名。
  private func installSource() -> String {
    #if targetEnvironment(simulator)
      return "other"
    #else
      // 只有 Xcode 直装、Ad Hoc、企业包带描述文件，App Store 和 TestFlight 包没有。
      if Bundle.main.path(forResource: "embedded", ofType: "mobileprovision") != nil {
        return "other"
      }
      switch Bundle.main.appStoreReceiptURL?.lastPathComponent {
      case "receipt": return "appStore"
      case "sandboxReceipt": return "testFlight"
      default: return "other"
      }
    #endif
  }
}

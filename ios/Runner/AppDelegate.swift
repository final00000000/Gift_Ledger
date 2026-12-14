import UIKit
import Flutter

@UIApplicationMain
@objc class AppDelegate: FlutterAppDelegate {
  private var appearanceChannel: FlutterMethodChannel?
  private let appearanceKey = "gift_ledger.theme_mode"

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    applyAppearance(UserDefaults.standard.string(forKey: appearanceKey) ?? "system")
    if let controller = window?.rootViewController as? FlutterViewController {
      appearanceChannel = FlutterMethodChannel(
        name: "gift_ledger/appearance", binaryMessenger: controller.binaryMessenger)
      appearanceChannel?.setMethodCallHandler { [weak self] call, result in
        guard call.method == "setThemeMode" else {
          result(FlutterMethodNotImplemented)
          return
        }
        guard let args = call.arguments as? [String: Any],
              let mode = args["mode"] as? String,
              ["system", "light", "dark"].contains(mode) else {
          result(FlutterError(code: "BAD_ARGS", message: "Unknown theme mode", details: nil))
          return
        }
        guard let self = self else { result(nil); return }
        UserDefaults.standard.set(mode, forKey: self.appearanceKey)
        self.applyAppearance(mode)
        result(nil)
      }
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  private func applyAppearance(_ mode: String) {
    if #available(iOS 13.0, *) {
      // 恢复 unspecified 才能重新跟随系统，不能以当前解析亮度替代用户选择。
      window?.overrideUserInterfaceStyle = mode == "dark" ? .dark
        : mode == "light" ? .light : .unspecified
    }
  }
}

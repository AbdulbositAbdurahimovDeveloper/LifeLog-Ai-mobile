import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    // Yangi versiyani bilish uchun o'rnatilgan versiya: lib/features/update/update.dart
    FlutterMethodChannel(
      name: "uz.abdulbosit.calorie/update",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    ).setMethodCallHandler { call, result in
      guard call.method == "info" else { return result(FlutterMethodNotImplemented) }
      result(["version": Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""])
    }
  }
}

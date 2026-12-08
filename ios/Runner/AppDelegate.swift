import Flutter
import QuickLook
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let messenger = engineBridge.applicationRegistrar.messenger()
    Bridges.register(with: messenger)
    FlutterMethodChannel(name: "youcan/time_zone", binaryMessenger: messenger)
      .setMethodCallHandler { call, result in
        if call.method == "local" {
          result(TimeZone.autoupdatingCurrent.identifier)
        } else {
          result(FlutterMethodNotImplemented)
        }
      }

    FlutterMethodChannel(name: "youcan/connect_document", binaryMessenger: messenger)
      .setMethodCallHandler { call, result in
        guard call.method == "previewPdf" else { result(FlutterMethodNotImplemented); return }
        guard let document = call.arguments as? [String: Any],
          let bytes = document["bytes"] as? FlutterStandardTypedData,
          let filename = document["filename"] as? String,
          let root = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive })?.keyWindow?.rootViewController
        else {
          result(FlutterError(code: "preview_unavailable", message: "Could not open this document.", details: nil))
          return
        }
        do {
          let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".pdf")
          try bytes.data.write(to: url, options: [.atomic, .completeFileProtection])
          var presenter = root
          while let presented = presenter.presentedViewController { presenter = presented }
          presenter.present(ConnectPDFPreview(url: url, title: filename), animated: true)
          result(nil)
        } catch {
          result(FlutterError(code: "preview_unavailable", message: "Could not open this document.", details: nil))
        }
      }
  }
}

private final class ConnectPDFPreview: QLPreviewController, QLPreviewControllerDataSource {
  private final class Item: NSObject, QLPreviewItem {
    let previewItemURL: URL?
    let previewItemTitle: String?

    init(url: URL, title: String) {
      previewItemURL = url
      previewItemTitle = title
    }
  }

  private let url: URL
  private let item: Item

  init(url: URL, title: String) {
    self.url = url
    item = Item(url: url, title: title)
    super.init(nibName: nil, bundle: nil)
    dataSource = self
  }

  required init?(coder: NSCoder) { nil }

  deinit { try? FileManager.default.removeItem(at: url) }

  func numberOfPreviewItems(in controller: QLPreviewController) -> Int { 1 }

  func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem {
    item
  }
}

import Foundation
import UIKit
import Capacitor

extension Notification.Name {
    static let eyeTestDeepLink = Notification.Name("EyeTestDeepLinkReceived")
}

/// iOS 跨 App 跳轉與 eyetest:// 深度連結接收外掛
/// 支援跳轉至系統內建 App（如 photos-redirect:// 照片、mobilenotes:// 備忘錄、shortcuts:// 捷徑）或自訂 App URL Scheme。
@objc(AppSwitcherPlugin)
public class AppSwitcherPlugin: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "AppSwitcherPlugin"
    public let jsName = "AppSwitcher"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "openApp", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "canOpen", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "getLastDeepLink", returnType: CAPPluginReturnPromise)
    ]

    public static var pendingDeepLinkUrl: String?
    private var deepLinkObserver: NSObjectProtocol?

    public override func load() {
        super.load()
        deepLinkObserver = NotificationCenter.default.addObserver(
            forName: .eyeTestDeepLink,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let self = self, let urlStr = note.object as? String else { return }
            AppSwitcherPlugin.pendingDeepLinkUrl = urlStr
            self.notifyListeners("deepLink", data: [
                "url": urlStr,
                "timestamp": Int(Date().timeIntervalSince1970 * 1000)
            ])
        }
    }

    @objc func openApp(_ call: CAPPluginCall) {
        guard let raw = call.getString("url")?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty,
              let url = URL(string: raw) else {
            call.resolve(["opened": false, "error": "無效的跳轉網址"])
            return
        }

        DispatchQueue.main.async {
            UIApplication.shared.open(url, options: [:]) { success in
                call.resolve([
                    "opened": success,
                    "url": raw
                ])
            }
        }
    }

    @objc func canOpen(_ call: CAPPluginCall) {
        guard let raw = call.getString("url")?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty,
              let url = URL(string: raw) else {
            call.resolve(["canOpen": false])
            return
        }

        DispatchQueue.main.async {
            let ok = UIApplication.shared.canOpenURL(url)
            call.resolve(["canOpen": ok, "url": raw])
        }
    }

    @objc func getLastDeepLink(_ call: CAPPluginCall) {
        let url = AppSwitcherPlugin.pendingDeepLinkUrl ?? ""
        AppSwitcherPlugin.pendingDeepLinkUrl = nil
        call.resolve(["url": url])
    }

    deinit {
        if let obs = deepLinkObserver {
            NotificationCenter.default.removeObserver(obs)
        }
    }
}

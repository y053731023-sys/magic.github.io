import Foundation
import UIKit
import Capacitor

/// iOS 實體紅外線近接感應器 Capacitor 外掛
/// 使用 UIDevice.current.isProximityMonitoringEnabled 讀取 iPhone 頂部紅外線感應器，完全不開啟相機、零綠點。
@objc(InfraredProximityPlugin)
public class InfraredProximityPlugin: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "InfraredProximityPlugin"
    public let jsName = "InfraredProximity"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "isAvailable", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "start", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "stop", returnType: CAPPluginReturnPromise)
    ]

    private var isMonitoring = false
    private var observer: NSObjectProtocol?

    @objc func isAvailable(_ call: CAPPluginCall) {
        DispatchQueue.main.async {
            let device = UIDevice.current
            let prev = device.isProximityMonitoringEnabled
            device.isProximityMonitoringEnabled = true
            let supported = device.isProximityMonitoringEnabled
            device.isProximityMonitoringEnabled = prev
            call.resolve([
                "available": supported,
                "platform": "ios"
            ])
        }
    }

    @objc func start(_ call: CAPPluginCall) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            let device = UIDevice.current
            device.isProximityMonitoringEnabled = true

            if !device.isProximityMonitoringEnabled {
                call.resolve(["started": false, "available": false])
                return
            }

            if self.observer == nil {
                self.observer = NotificationCenter.default.addObserver(
                    forName: UIDevice.proximityStateDidChangeNotification,
                    object: device,
                    queue: .main
                ) { [weak self] _ in
                    guard let self = self, self.isMonitoring else { return }
                    let isNear = UIDevice.current.proximityState
                    self.notifyListeners("proximityChange", data: [
                        "near": isNear,
                        "timestamp": Int(Date().timeIntervalSince1970 * 1000)
                    ])
                }
            }

            self.isMonitoring = true
            call.resolve(["started": true, "available": true])
        }
    }

    @objc func stop(_ call: CAPPluginCall) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.stopInternal()
            call.resolve(["stopped": true])
        }
    }

    private func stopInternal() {
        isMonitoring = false
        UIDevice.current.isProximityMonitoringEnabled = false
        if let obs = observer {
            NotificationCenter.default.removeObserver(obs)
            observer = nil
        }
    }

    deinit {
        if Thread.isMainThread {
            stopInternal()
        } else {
            DispatchQueue.main.sync {
                self.stopInternal()
            }
        }
    }
}

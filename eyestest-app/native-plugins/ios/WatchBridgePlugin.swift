import Foundation
import WatchConnectivity
import Capacitor

/// iPhone 端 Apple Watch 雙向連動外掛（WatchConnectivity / WCSession）
/// 接收手錶「右半下一步／左半上一步」指令，並即時將目前步驟與鎖定狀態同步回手錶。
@objc(WatchBridgePlugin)
public class WatchBridgePlugin: CAPPlugin, CAPBridgedPlugin, WCSessionDelegate {
    public let identifier = "WatchBridgePlugin"
    public let jsName = "WatchBridge"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "getStatus", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "syncState", returnType: CAPPluginReturnPromise)
    ]

    public override func load() {
        super.load()
        if WCSession.isSupported() {
            let session = WCSession.default
            session.delegate = self
            session.activate()
        }
    }

    @objc func getStatus(_ call: CAPPluginCall) {
        guard WCSession.isSupported() else {
            call.resolve([
                "supported": false,
                "paired": false,
                "watchAppInstalled": false,
                "reachable": false
            ])
            return
        }
        let s = WCSession.default
        call.resolve([
            "supported": true,
            "paired": s.isPaired,
            "watchAppInstalled": s.isWatchAppInstalled,
            "reachable": s.isReachable
        ])
    }

    @objc func syncState(_ call: CAPPluginCall) {
        guard WCSession.isSupported() else {
            call.resolve(["synced": false])
            return
        }

        let payload: [String: Any] = [
            "stepIndex": call.getInt("stepIndex") ?? 0,
            "totalSteps": call.getInt("totalSteps") ?? 0,
            "effectName": call.getString("effectName") ?? "",
            "magicMode": call.getBool("magicMode") ?? false,
            "locked": call.getBool("locked") ?? false,
            "updatedAt": Int(Date().timeIntervalSince1970 * 1000)
        ]

        let session = WCSession.default
        if session.activationState == .activated {
            // 1. 透過 applicationContext 確保手錶喚醒時永遠拿到最新狀態
            try? session.updateApplicationContext(payload)
            // 2. 若手錶在前景連線中，直接即時推播（< 30ms）
            if session.isReachable {
                session.sendMessage(payload, replyHandler: nil, errorHandler: nil)
            }
        }
        call.resolve(["synced": true, "reachable": session.isReachable])
    }

    // MARK: - WCSessionDelegate
    public func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        emitReachability(session)
    }

    public func sessionDidBecomeInactive(_ session: WCSession) {}

    public func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    public func sessionReachabilityDidChange(_ session: WCSession) {
        emitReachability(session)
    }

    public func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        handleIncomingWatchMessage(message)
    }

    public func session(
        _ session: WCSession,
        didReceiveMessage message: [String: Any],
        replyHandler: @escaping ([String: Any]) -> Void
    ) {
        handleIncomingWatchMessage(message)
        replyHandler(["ok": true])
    }

    private func handleIncomingWatchMessage(_ message: [String: Any]) {
        guard let cmd = message["cmd"] as? String else { return }
        DispatchQueue.main.async { [weak self] in
            self?.notifyListeners("watchCommand", data: [
                "cmd": cmd,
                "timestamp": Int(Date().timeIntervalSince1970 * 1000)
            ])
        }
    }

    private func emitReachability(_ session: WCSession) {
        DispatchQueue.main.async { [weak self] in
            self?.notifyListeners("watchReachability", data: [
                "supported": true,
                "paired": session.isPaired,
                "watchAppInstalled": session.isWatchAppInstalled,
                "reachable": session.isReachable
            ])
        }
    }
}

import Foundation
import WatchConnectivity
import WatchKit

/// Apple Watch 端雙向通訊管理員
/// 負責把右半「下一步」／左半「上一步」輕點送到 iPhone，並即時接收 iPhone 同步回來的目前步驟與鎖定狀態。
final class WatchSessionManager: NSObject, ObservableObject, WCSessionDelegate {
    @Published var isReachable: Bool = false
    @Published var stepIndex: Int = 0
    @Published var totalSteps: Int = 0
    @Published var effectName: String = ""
    @Published var magicMode: Bool = false
    @Published var locked: Bool = false

    private var lastTapAt: TimeInterval = 0

    override init() {
        super.init()
        if WCSession.isSupported() {
            let session = WCSession.default
            session.delegate = self
            session.activate()
        }
    }

    func sendStepCommand(_ cmd: String) {
        // 已執行到最後一步鎖定時，自動忽略後續點擊防誤觸
        if locked { return }

        let now = Date().timeIntervalSince1970
        if now - lastTapAt < 0.18 { return }
        lastTapAt = now

        let session = WCSession.default
        guard session.activationState == .activated, session.isReachable else {
            WKInterfaceDevice.current().play(.failure)
            return
        }

        WKInterfaceDevice.current().play(.click)
        session.sendMessage(["cmd": cmd], replyHandler: nil, errorHandler: nil)
    }

    func requestSync() {
        let session = WCSession.default
        guard session.activationState == .activated, session.isReachable else { return }
        session.sendMessage(["cmd": "syncRequest"], replyHandler: nil, errorHandler: nil)
    }

    private func applyState(_ payload: [String: Any]) {
        DispatchQueue.main.async {
            let prevLocked = self.locked
            if let idx = payload["stepIndex"] as? Int { self.stepIndex = idx }
            if let total = payload["totalSteps"] as? Int { self.totalSteps = total }
            if let name = payload["effectName"] as? String { self.effectName = name }
            if let active = payload["magicMode"] as? Bool { self.magicMode = active }
            if let isLocked = payload["locked"] as? Bool { self.locked = isLocked }

            // 剛進入終點鎖定時，手腕輕震提醒「最後一步已鎖定」
            if self.locked && !prevLocked {
                WKInterfaceDevice.current().play(.notification)
            }
        }
    }

    // MARK: - WCSessionDelegate
    func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        DispatchQueue.main.async {
            self.isReachable = session.isReachable
        }
        if !session.receivedApplicationContext.isEmpty {
            applyState(session.receivedApplicationContext)
        }
        if session.isReachable {
            requestSync()
        }
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        DispatchQueue.main.async {
            self.isReachable = session.isReachable
        }
        if session.isReachable {
            requestSync()
        }
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        applyState(message)
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        applyState(applicationContext)
    }
}

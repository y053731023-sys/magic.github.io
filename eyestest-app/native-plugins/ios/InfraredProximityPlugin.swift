import Foundation
import UIKit
import AVFoundation
import Capacitor

/// iOS 雙模式原生紅外線感應外掛：
/// 1. mode = "proximity"：實體近接紅外線（UIDevice.isProximityMonitoringEnabled），完全無鏡頭綠點、暗室精準（系統預設靠近時會短暫黑屏）。
/// 2. mode = "truedepth"：Face ID TrueDepth 紅外線深度測距（AVDepthData），螢幕完全不黑屏、可自訂公分距離、暗室精準（右上角會有蘋果硬體綠點）。
@objc(InfraredProximityPlugin)
public class InfraredProximityPlugin: CAPPlugin, CAPBridgedPlugin, AVCaptureDepthDataOutputDelegate {
    public let identifier = "InfraredProximityPlugin"
    public let jsName = "InfraredProximity"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "isAvailable", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "start", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "updateThreshold", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "stop", returnType: CAPPluginReturnPromise)
    ]

    private var activeMode: String = "proximity"
    private var isMonitoring = false

    // Mode 1: UIDevice 實體近接紅外線
    private var proximityObserver: NSObjectProtocol?

    // Mode 2: TrueDepth 紅外線深度測距
    private let depthQueue = DispatchQueue(label: "com.eyetest.truedepth", qos: .userInteractive)
    private var captureSession: AVCaptureSession?
    private var thresholdCm: Float = 15.0
    private var trueDepthIsNear = false
    private var lastSampleTime: CFTimeInterval = 0
    private var lastReadingEmitTime: CFTimeInterval = 0

    private func hasTrueDepthHardware() -> Bool {
        return AVCaptureDevice.default(.builtInTrueDepthCamera, for: .video, position: .front) != nil
    }

    @objc func isAvailable(_ call: CAPPluginCall) {
        let trueDepthOk = hasTrueDepthHardware()
        DispatchQueue.main.async {
            let device = UIDevice.current
            let prev = device.isProximityMonitoringEnabled
            device.isProximityMonitoringEnabled = true
            let proximityOk = device.isProximityMonitoringEnabled
            device.isProximityMonitoringEnabled = prev
            call.resolve([
                "available": proximityOk || trueDepthOk,
                "proximityAvailable": proximityOk,
                "trueDepthAvailable": trueDepthOk,
                "platform": "ios"
            ])
        }
    }

    @objc func updateThreshold(_ call: CAPPluginCall) {
        if let cm = call.getFloat("thresholdCm") {
            let clamped = max(5.0, min(40.0, cm))
            depthQueue.async { [weak self] in
                self?.thresholdCm = clamped
            }
        }
        call.resolve(["ok": true])
    }

    @objc func start(_ call: CAPPluginCall) {
        let requestedMode = call.getString("mode") ?? "proximity"
        if let cm = call.getFloat("thresholdCm") {
            thresholdCm = max(5.0, min(40.0, cm))
        }

        stopAllInternal { [weak self] in
            guard let self = self else { return }
            self.activeMode = requestedMode
            if requestedMode == "truedepth" {
                self.startTrueDepth(call)
            } else {
                self.startProximity(call)
            }
        }
    }

    @objc func stop(_ call: CAPPluginCall) {
        stopAllInternal {
            call.resolve(["stopped": true])
        }
    }

    // MARK: - Mode 1: UIDevice 實體近接紅外線（無綠點）
    private func startProximity(_ call: CAPPluginCall) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            let device = UIDevice.current
            device.isProximityMonitoringEnabled = true

            if !device.isProximityMonitoringEnabled {
                call.resolve(["started": false, "available": false, "mode": "proximity"])
                return
            }

            if self.proximityObserver == nil {
                self.proximityObserver = NotificationCenter.default.addObserver(
                    forName: UIDevice.proximityStateDidChangeNotification,
                    object: device,
                    queue: .main
                ) { [weak self] _ in
                    guard let self = self, self.isMonitoring, self.activeMode == "proximity" else { return }
                    let isNear = UIDevice.current.proximityState
                    self.notifyListeners("proximityChange", data: [
                        "near": isNear,
                        "mode": "proximity",
                        "timestamp": Int(Date().timeIntervalSince1970 * 1000)
                    ])
                }
            }

            self.isMonitoring = true
            call.resolve(["started": true, "available": true, "mode": "proximity"])
        }
    }

    // MARK: - Mode 2: Face ID TrueDepth 紅外線測距（不黑屏）
    private func startTrueDepth(_ call: CAPPluginCall) {
        guard let device = AVCaptureDevice.default(.builtInTrueDepthCamera, for: .video, position: .front) else {
            call.resolve(["started": false, "available": false, "mode": "truedepth", "error": "此裝置無 TrueDepth 紅外線模組"])
            return
        }

        let status = AVCaptureDevice.authorizationStatus(for: .video)
        if status == .denied || status == .restricted {
            call.resolve(["started": false, "available": true, "mode": "truedepth", "error": "請於 iPhone 設定允許 EyeTest 使用相機以啟用 TrueDepth 測距"])
            return
        }

        let launchSession = { [weak self] in
            guard let self = self else { return }
            self.depthQueue.async {
                let session = AVCaptureSession()
                session.beginConfiguration()
                if session.canSetSessionPreset(.vga640x480) {
                    session.sessionPreset = .vga640x480
                }

                guard let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input) else {
                    session.commitConfiguration()
                    call.resolve(["started": false, "mode": "truedepth", "error": "無法建立 TrueDepth 輸入"])
                    return
                }
                session.addInput(input)

                let depthOutput = AVCaptureDepthDataOutput()
                depthOutput.isFilteringEnabled = true
                depthOutput.alwaysDiscardsLateDepthData = true
                guard session.canAddOutput(depthOutput) else {
                    session.commitConfiguration()
                    call.resolve(["started": false, "mode": "truedepth", "error": "無法建立 TrueDepth 深度輸出"])
                    return
                }
                session.addOutput(depthOutput)

                // 選取支援深度資料的格式
                if let format = device.formats.first(where: { !$0.supportedDepthDataFormats.isEmpty }) {
                    do {
                        try device.lockForConfiguration()
                        device.activeFormat = format
                        if let depthFormat = format.supportedDepthDataFormats.first(where: {
                            CMFormatDescriptionGetMediaSubType($0.formatDescription) == kCVPixelFormatType_DepthFloat32
                        }) ?? format.supportedDepthDataFormats.first {
                            device.activeDepthDataFormat = depthFormat
                        }
                        device.unlockForConfiguration()
                    } catch {
                        // 使用預設格式繼續
                    }
                }

                depthOutput.setDelegate(self, callbackQueue: self.depthQueue)
                if let conn = depthOutput.connection(with: .depthData) {
                    conn.isEnabled = true
                }

                session.commitConfiguration()
                self.trueDepthIsNear = false
                self.lastSampleTime = 0
                self.lastReadingEmitTime = 0
                self.captureSession = session
                self.isMonitoring = true
                session.startRunning()

                call.resolve(["started": true, "available": true, "mode": "truedepth"])
            }
        }

        if status == .authorized {
            launchSession()
        } else {
            AVCaptureDevice.requestAccess(for: .video) { granted in
                if granted {
                    launchSession()
                } else {
                    call.resolve(["started": false, "available": true, "mode": "truedepth", "error": "未授予 TrueDepth 權限"])
                }
            }
        }
    }

    public func depthDataOutput(
        _ output: AVCaptureDepthDataOutput,
        didOutput depthData: AVDepthData,
        timestamp: CMTime,
        connection: AVCaptureConnection
    ) {
        guard isMonitoring, activeMode == "truedepth" else { return }

        let now = CACurrentMediaTime()
        if now - lastSampleTime < 0.045 { return }
        lastSampleTime = now

        let converted = depthData.converting(toDepthDataType: kCVPixelFormatType_DepthFloat32)
        let buffer = converted.depthDataMap
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }

        guard let baseAddr = CVPixelBufferGetBaseAddress(buffer) else { return }
        let width = CVPixelBufferGetWidth(buffer)
        let height = CVPixelBufferGetHeight(buffer)
        let bytesPerRow = CVPixelBufferGetBytesPerRow(buffer)

        // 取中央 40% x 40% 區域抽樣（忽略遠景與邊角雜訊）
        let startX = Int(Double(width) * 0.3)
        let endX = Int(Double(width) * 0.7)
        let startY = Int(Double(height) * 0.3)
        let endY = Int(Double(height) * 0.7)
        let stepX = max(1, (endX - startX) / 8)
        let stepY = max(1, (endY - startY) / 8)

        var samples: [Float] = []
        samples.reserveCapacity(81)

        var y = startY
        while y < endY {
            let rowPtr = baseAddr.advanced(by: y * bytesPerRow).assumingMemoryBound(to: Float32.self)
            var x = startX
            while x < endX {
                let meters = rowPtr[x]
                if meters.isFinite && meters > 0.02 && meters < 2.5 {
                    samples.append(meters * 100.0)
                }
                x += stepX
            }
            y += stepY
        }

        guard !samples.isEmpty else { return }
        samples.sort()
        // 取第 25 百分位（反應最靠近鏡頭的手掌距離，又比單一最小值抗雜訊）
        let distCm = samples[samples.count / 4]

        // 每 150ms 回報一次即時距離給後台測試條
        if now - lastReadingEmitTime >= 0.15 {
            lastReadingEmitTime = now
            notifyListeners("depthReading", data: [
                "distanceCm": Int(round(distCm)),
                "near": trueDepthIsNear
            ])
        }

        let triggerCm = thresholdCm
        let releaseCm = thresholdCm + 4.0 // 4cm 遲滯防抖

        if !trueDepthIsNear && distCm <= triggerCm {
            trueDepthIsNear = true
            notifyListeners("proximityChange", data: [
                "near": true,
                "distanceCm": Int(round(distCm)),
                "mode": "truedepth",
                "timestamp": Int(Date().timeIntervalSince1970 * 1000)
            ])
        } else if trueDepthIsNear && distCm >= releaseCm {
            trueDepthIsNear = false
            notifyListeners("proximityChange", data: [
                "near": false,
                "distanceCm": Int(round(distCm)),
                "mode": "truedepth",
                "timestamp": Int(Date().timeIntervalSince1970 * 1000)
            ])
        }
    }

    // MARK: - 統一停止
    private func stopAllInternal(completion: (() -> Void)? = nil) {
        isMonitoring = false
        trueDepthIsNear = false

        DispatchQueue.main.async { [weak self] in
            guard let self = self else {
                completion?()
                return
            }
            UIDevice.current.isProximityMonitoringEnabled = false
            if let obs = self.proximityObserver {
                NotificationCenter.default.removeObserver(obs)
                self.proximityObserver = nil
            }

            self.depthQueue.async {
                if let session = self.captureSession {
                    if session.isRunning {
                        session.stopRunning()
                    }
                    self.captureSession = nil
                }
                completion?()
            }
        }
    }

    deinit {
        stopAllInternal()
    }
}

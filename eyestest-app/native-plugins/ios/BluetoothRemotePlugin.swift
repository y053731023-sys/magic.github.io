import Foundation
import UIKit
import AVFoundation
import MediaPlayer
import Capacitor

/// iOS 藍牙自拍器／音量鍵遙控器原生攔截外掛
/// 原理：隱藏系統 MPVolumeView 並監聽 AVAudioSession.outputVolume 變化，再自動拉回中段音量，
/// 讓便宜的藍牙自拍器（AB Shutter3 等）可以無限次觸發下一步／上一步，且畫面完全不顯示系統音量條！
@objc(BluetoothRemotePlugin)
public class BluetoothRemotePlugin: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "BluetoothRemotePlugin"
    public let jsName = "BluetoothRemote"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "isAvailable", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "start", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "stop", returnType: CAPPluginReturnPromise)
    ]

    private var isActive = false
    private var isResettingVolume = false
    private var initialVolume: Float = 0.5
    private var anchorVolume: Float = 0.5
    private var volumeObservation: NSKeyValueObservation?
    private var hiddenVolumeView: MPVolumeView?
    private weak var volumeSlider: UISlider?

    @objc func isAvailable(_ call: CAPPluginCall) {
        call.resolve([
            "available": true,
            "supportsVolumeKeys": true,
            "platform": "ios"
        ])
    }

    @objc func start(_ call: CAPPluginCall) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            if self.isActive {
                call.resolve(["started": true])
                return
            }

            let session = AVAudioSession.sharedInstance()
            do {
                try session.setCategory(.ambient, options: [.mixWithOthers])
                try session.setActive(true)
            } catch {
                // 即使設定失敗仍嘗試掛載監聽
            }

            self.initialVolume = session.outputVolume
            // 將基準停在中間區間，確保按「音量＋」或「音量－」永遠有變化空間
            self.anchorVolume = (self.initialVolume > 0.25 && self.initialVolume < 0.75) ? self.initialVolume : 0.5

            // 加入隱藏的 MPVolumeView 以抑制系統音量 HUD 彈出
            if self.hiddenVolumeView == nil {
                let vv = MPVolumeView(frame: CGRect(x: -1000, y: -1000, width: 1, height: 1))
                vv.alpha = 0.01
                vv.isUserInteractionEnabled = false
                if let hostView = self.bridge?.viewController?.view {
                    hostView.addSubview(vv)
                }
                self.hiddenVolumeView = vv
                self.volumeSlider = vv.subviews.first(where: { $0 is UISlider }) as? UISlider
            }

            // 若原本音量在極端值（0 或 1），先拉到基準點
            if abs(session.outputVolume - self.anchorVolume) > 0.02 {
                self.resetVolumeTo(self.anchorVolume)
            }

            self.volumeObservation = session.observe(\.outputVolume, options: [.new, .old]) { [weak self] _, change in
                guard let self = self, self.isActive, !self.isResettingVolume else { return }
                guard let newVal = change.newValue, let oldVal = change.oldValue else { return }
                if abs(newVal - oldVal) < 0.001 { return }

                let keyName = (newVal > oldVal) ? "VolumeUp" : "VolumeDown"
                self.notifyListeners("remoteKey", data: [
                    "key": keyName,
                    "source": "ios-volume",
                    "timestamp": Int(Date().timeIntervalSince1970 * 1000)
                ])

                // 自動把音量悄悄拉回基準值，讓自拍器可無限次觸發
                self.resetVolumeTo(self.anchorVolume)
            }

            self.isActive = true
            call.resolve(["started": true])
        }
    }

    @objc func stop(_ call: CAPPluginCall) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.stopInternal()
            call.resolve(["stopped": true])
        }
    }

    private func resetVolumeTo(_ target: Float) {
        guard let slider = self.volumeSlider else { return }
        self.isResettingVolume = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            slider.value = target
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) { [weak self] in
                self?.isResettingVolume = false
            }
        }
    }

    private func stopInternal() {
        isActive = false
        volumeObservation?.invalidate()
        volumeObservation = nil

        if let slider = volumeSlider {
            isResettingVolume = true
            slider.value = initialVolume
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
                self?.isResettingVolume = false
            }
        }
        hiddenVolumeView?.removeFromSuperview()
        hiddenVolumeView = nil
        volumeSlider = nil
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

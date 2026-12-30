import UIKit
import Capacitor

/// 自動註冊本機 InfraredProximityPlugin 並鎖定直式顯示的 BridgeViewController
class EyeTestBridgeViewController: CAPBridgeViewController {
    override open func capacitorDidLoad() {
        bridge?.registerPluginInstance(InfraredProximityPlugin())
    }

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        return .portrait
    }

    override var prefersStatusBarHidden: Bool {
        return false
    }
}

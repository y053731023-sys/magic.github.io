import UIKit
import Capacitor

/// 自動註冊本機 InfraredProximityPlugin 與 AppSwitcherPlugin，並鎖定直式顯示
class EyeTestBridgeViewController: CAPBridgeViewController {
    override open func capacitorDidLoad() {
        bridge?.registerPluginInstance(InfraredProximityPlugin())
        bridge?.registerPluginInstance(AppSwitcherPlugin())
    }

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        return .portrait
    }

    override var prefersStatusBarHidden: Bool {
        return false
    }
}

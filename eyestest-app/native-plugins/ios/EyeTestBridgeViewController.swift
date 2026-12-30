import UIKit
import Capacitor

/// 自動註冊本機 InfraredProximityPlugin、AppSwitcherPlugin 與 BluetoothRemotePlugin，並鎖定直式顯示
class EyeTestBridgeViewController: CAPBridgeViewController {
    override open func capacitorDidLoad() {
        bridge?.registerPluginInstance(InfraredProximityPlugin())
        bridge?.registerPluginInstance(AppSwitcherPlugin())
        bridge?.registerPluginInstance(BluetoothRemotePlugin())
    }

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        return .portrait
    }

    override var prefersStatusBarHidden: Bool {
        return false
    }
}

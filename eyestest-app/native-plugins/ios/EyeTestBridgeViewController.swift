import UIKit
import Capacitor

/// 自動註冊本機 InfraredProximityPlugin、AppSwitcherPlugin、BluetoothRemotePlugin 與 WatchBridgePlugin，並鎖定直式顯示
open class EyeTestBridgeViewController: CAPBridgeViewController {
    override open func capacitorDidLoad() {
        bridge?.registerPluginInstance(InfraredProximityPlugin())
        bridge?.registerPluginInstance(AppSwitcherPlugin())
        bridge?.registerPluginInstance(BluetoothRemotePlugin())
        bridge?.registerPluginInstance(WatchBridgePlugin())
    }

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        return .portrait
    }

    override var prefersStatusBarHidden: Bool {
        return false
    }
}

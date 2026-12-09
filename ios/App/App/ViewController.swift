import UIKit
import Capacitor

/// Bridge view controller for ChapterOnce. Registers the app-local
/// ChapterBridgePlugin plugin before the page loads.
class ViewController: CAPBridgeViewController {
    override func capacitorDidLoad() {
        bridge?.registerPluginInstance(ChapterBridgePlugin())
    }
}

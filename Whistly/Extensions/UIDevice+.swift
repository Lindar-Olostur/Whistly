#if os(iOS)
import UIKit

extension UIDevice {
    static var isIPad: Bool {
        UIDevice.current.userInterfaceIdiom == .pad
    }
}

typealias Device = UIDevice
#elseif os(macOS)
import AppKit

enum Device {
    static var isIPad: Bool {
        false
    }
}
#endif

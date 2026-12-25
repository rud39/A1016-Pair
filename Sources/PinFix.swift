import Foundation
import IOBluetooth

/// Works around a macOS 26 bug in legacy (pre-2.1) Bluetooth pairing.
///
/// bluetoothd logs "Received a new pincode request", but IOBluetooth sees the request as
/// pairing type 0 ("Just Works") and accepts it with an empty key, so the keyboard never gets
/// a PIN. We replace that one handler inside our own process and answer with the real PIN
/// (type 6). Nothing on disk or in other processes is changed.
/// Seen until the keyboard was paired for the first time; later requests arrived as type 6
/// and take the normal path through IOBluetoothDevicePairDelegate.
enum PinFix {
    /// Address ("00-0a-95-xx-xx-xx") we are pairing right now. Other devices are never touched.
    static var armedAddress: String?
    static var onPinSent: (() -> Void)?
    static var log: (String) -> Void = { _ in }

    static let pin = "000000"
    private static let justWorks = 0
    private static let pinCode = 6

    static let isInstalled: Bool = install()

    /// Same conversion that -[IOBluetoothDevicePair replyPINCode:PINCode:] uses.
    static func pairingCode(_ pin: String) -> Int64? {
        let sel = NSSelectorFromString("preSSPStringToPairingCode:")
        guard let c = NSClassFromString("CBUtil"), let m = class_getClassMethod(c, sel) else { return nil }
        typealias Fn = @convention(c) (AnyClass, Selector, NSString) -> Int64
        return unsafeBitCast(method_getImplementation(m), to: Fn.self)(c, sel, pin as NSString)
    }

    private static func install() -> Bool {
        let requestSel = NSSelectorFromString("pairingAgent:peerDidRequestPairing:type:passkey:")
        let replySel = NSSelectorFromString("pairPeer:forType:withKey:")
        guard let c = NSClassFromString("IOBluetoothCoreBluetoothCoordinator"),
              let request = class_getInstanceMethod(c, requestSel),
              let reply = class_getInstanceMethod(c, replySel),
              let code = pairingCode(pin) else { return false }

        typealias Request = @convention(c) (AnyObject, Selector, AnyObject?, AnyObject?, Int, AnyObject?) -> Void
        typealias Reply = @convention(c) (AnyObject, Selector, AnyObject?, Int, NSNumber) -> Void
        let original = unsafeBitCast(method_getImplementation(request), to: Request.self)
        let sendReply = unsafeBitCast(method_getImplementation(reply), to: Reply.self)

        let handler: @convention(block) (AnyObject, AnyObject?, AnyObject?, Int, AnyObject?) -> Void = { me, agent, peer, type, key in
            if type == justWorks, let peer, let address = armedAddress,
               String(describing: peer).lowercased().contains(address.replacingOccurrences(of: "-", with: ":").lowercased()) {
                sendReply(me, replySel, peer, pinCode, NSNumber(value: code))
                DispatchQueue.main.async { log("PIN request arrived as type 0, answered with the PIN"); onPinSent?() }
                return
            }
            DispatchQueue.main.async { log("pairing request, type \(type)") }
            original(me, requestSel, agent, peer, type, key)
        }
        method_setImplementation(request, imp_implementationWithBlock(handler))
        return true
    }
}

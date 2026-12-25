import AppKit
import IOBluetooth

struct Candidate: Identifiable, Equatable {
    let id: String          // "00-0a-95-xx-xx-xx"
    let name: String
}

enum Step: Equatable {
    case idle, search, choose([Candidate]), type(String), checking, done, asleep, failed, unsupported
}

final class Pairer: NSObject, ObservableObject, IOBluetoothDeviceInquiryDelegate, IOBluetoothDevicePairDelegate {
    @Published var step: Step = .idle
    @Published var tries = 0
    @Published var misses = 0

    private var inquiry: IOBluetoothDeviceInquiry?
    private var pair: IOBluetoothDevicePair?
    private var device: IOBluetoothDevice?
    private var others: [String: IOBluetoothDevice] = [:]
    private var watchdog: Timer?
    private var searches = 0
    private var quickRetries = 0
    private(set) var journal: [String] = []

    /// Apple address blocks in use while the A1016 was on sale (checked against the IEEE registry).
    private static let applePrefixes: Set<String> = [
        "00-0a-27", "00-0a-95", "00-0d-93", "00-10-fa", "00-11-24", "00-14-51",
        "00-16-cb", "00-17-f2", "00-19-e3", "00-1b-63", "00-1d-4f"]

    override init() {
        super.init()
        PinFix.log = { [weak self] in self?.log($0) }
    }

    // MARK: log

    func log(_ s: String) {
        // Keep the vendor part of an address, hide the rest: the log is meant to be shared.
        let masked = s.replacingOccurrences(of: "([0-9a-fA-F]{2}([-:])[0-9a-fA-F]{2}[-:][0-9a-fA-F]{2})([-:][0-9a-fA-F]{2}){3}",
                                            with: "$1$2xx$2xx$2xx", options: .regularExpression)
        let line = "\(ISO8601DateFormatter().string(from: Date()).suffix(9).dropLast()) \(masked)"
        journal.append(line); print(line)
    }

    func copyLog() {
        let v = ProcessInfo.processInfo.operatingSystemVersionString
        #if arch(arm64)
        let cpu = "Apple silicon"
        #else
        let cpu = "Intel"
        #endif
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString((["macOS \(v), \(cpu)"] + journal).joined(separator: "\n"), forType: .string)
    }

    // MARK: recognising the keyboard

    private static func isKeyboard(_ d: IOBluetoothDevice) -> Bool {
        d.deviceClassMajor == 5 && d.deviceClassMinor & 0x10 != 0   // Peripheral, keyboard bit
    }
    private static func address(_ d: IOBluetoothDevice) -> String { (d.addressString ?? "").lowercased() }
    private static func looksLikeA1016(_ d: IOBluetoothDevice) -> Bool {
        applePrefixes.contains(String(address(d).prefix(8))) && (isKeyboard(d) || d.deviceClassMajor == 0)
    }

    // MARK: flow

    /// A keyboard that is already paired only needs a connection, never a new pairing.
    @discardableResult func checkExisting() -> Bool {
        let paired = (IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] ?? [])
            .filter { Self.looksLikeA1016($0) && Self.isKeyboard($0) }
        guard let d = paired.first(where: { $0.isConnected() }) ?? paired.first else { return false }
        if !d.isConnected() { _ = d.openConnection() }
        log("already paired \(Self.address(d)), connected=\(d.isConnected())")
        step = d.isConnected() ? .done : .asleep
        return true
    }

    func start() { if !checkExisting() { pairNew() } }

    func pairNew() {
        stop()
        guard PinFix.isInstalled else { log("PIN fix is not available"); step = .unsupported; return }
        tries = 0; searches = 0; misses = 0; others = [:]
        search()
    }

    func stop() {
        PinFix.armedAddress = nil
        watchdog?.invalidate()
        inquiry?.delegate = nil; inquiry?.stop(); inquiry = nil
        pair?.delegate = nil; pair?.stop(); pair = nil
        step = .idle
    }

    private func search() {
        watchdog?.invalidate()
        if tries >= 15 || searches >= 40 { log("giving up"); step = .failed; return }
        searches += 1
        if case .choose = step {} else { step = .search }
        let q = IOBluetoothDeviceInquiry(delegate: self)
        q?.inquiryLength = 5; q?.updateNewDeviceNames = false
        inquiry = q
        let r = q?.start() ?? kIOReturnError
        log("search \(searches), result \(r)")
        if r != kIOReturnSuccess {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
                guard let self, self.inquiry === q else { return }
                self.search()
            }
        }
    }

    func deviceInquiryDeviceFound(_ sender: IOBluetoothDeviceInquiry!, device d: IOBluetoothDevice!) {
        guard sender === inquiry, let d, !d.isPaired() else { return }
        if Self.looksLikeA1016(d) {
            log("found \(Self.address(d)), class \(d.deviceClassMajor)/\(d.deviceClassMinor)")
            use(d)
        } else if Self.isKeyboard(d) {
            // Some other keyboard: never pair it without asking.
            log("other keyboard \(Self.address(d))")
            others[Self.address(d)] = d
            step = .choose(others.map { Candidate(id: $0.key, name: $0.value.name ?? $0.key) }.sorted { $0.id < $1.id })
        }
    }

    func deviceInquiryComplete(_ sender: IOBluetoothDeviceInquiry!, error: IOReturn, aborted: Bool) {
        guard sender === inquiry else { return }
        inquiry = nil; misses += 1
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            guard let self, self.inquiry == nil else { return }
            switch self.step { case .search, .choose: self.search(); default: break }
        }
    }

    func choose(_ c: Candidate) { if let d = others[c.id] { log("chosen \(c.id)"); use(d) } }

    private func use(_ d: IOBluetoothDevice) {
        inquiry?.delegate = nil; inquiry?.stop(); inquiry = nil
        device = d; quickRetries = 0; misses = 0
        step = .search
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            guard let self, self.step == .search else { return }
            self.begin()
        }
    }

    private func begin() {
        guard let d = device else { return }
        tries += 1
        // The keyboard waits for its user to type the PIN before it asks the Mac for it,
        // so the code has to be on screen from the very start.
        step = .type(PinFix.pin)
        PinFix.armedAddress = Self.address(d)
        PinFix.onPinSent = { [weak self] in
            guard let self, self.pair != nil else { return }
            self.step = .checking
        }
        let p = IOBluetoothDevicePair(device: d)
        p?.delegate = self; pair = p
        let r = p?.start() ?? kIOReturnError
        log("pairing attempt \(tries), result \(r)")
        guard r == kIOReturnSuccess else { retry(); return }
        watchdog?.invalidate()
        watchdog = Timer.scheduledTimer(withTimeInterval: 45, repeats: false) { [weak self] _ in
            self?.log("timeout"); self?.retry()
        }
    }

    private func retry() {
        PinFix.armedAddress = nil
        watchdog?.invalidate()
        pair?.delegate = nil; pair?.stop(); pair = nil
        step = .search
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            guard let self, self.step == .search, self.inquiry == nil, self.pair == nil else { return }
            self.search()
        }
    }

    // MARK: IOBluetoothDevicePairDelegate

    /// Reached on systems where the request is reported correctly.
    func devicePairingPINCodeRequest(_ sender: Any!) {
        log("PIN request")
        var code = BluetoothPINCode()
        let bytes = Array(PinFix.pin.utf8)
        withUnsafeMutableBytes(of: &code) { $0.copyBytes(from: bytes) }
        pair?.replyPINCode(numericCast(bytes.count), pinCode: &code)
        step = .checking
    }

    func devicePairingUserPasskeyNotification(_ sender: Any!, passkey: BluetoothPasskey) {
        log("passkey shown"); step = .type(String(format: "%06d", passkey))
    }

    func devicePairingFinished(_ sender: Any!, error: IOReturn) {
        log("pairing finished, error 0x\(String(error, radix: 16))")
        PinFix.armedAddress = nil
        watchdog?.invalidate()
        guard step != .idle else { return }
        if error == kIOReturnSuccess {
            pair = nil
            if device?.isConnected() != true { _ = device?.openConnection() }
            log("paired=\(device?.isPaired() ?? false) connected=\(device?.isConnected() ?? false)")
            step = device?.isConnected() == true ? .done : .asleep
        } else if error & 0xff == 0x1f, quickRetries < 3 {
            quickRetries += 1; pair?.delegate = nil; pair = nil
            DispatchQueue.main.async { [weak self] in
                guard let self, self.step != .idle else { return }
                self.begin()
            }
        } else { retry() }
    }
}

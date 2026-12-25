import AppKit
import SwiftUI

setvbuf(stdout, nil, _IOLBF, 0)

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

MainActor.assumeIsolated {
    let args = CommandLine.arguments
    if args.contains("--selftest") {     // no Bluetooth access needed
        let ok = PinFix.isInstalled && PinFix.pairingCode("0000") == 0x30303030
        print("PIN fix available: \(ok)")
        exit(ok ? 0 : 1)
    }
    if let i = args.firstIndex(of: "--rhythm"), i + 1 < args.count {     // frames of the typing animation
        let sheet = VStack(spacing: 14) { ForEach([0.5, 1.3, 1.8, 3.6, 5.1, 5.8, 6.4, 8.6], id: \.self) { t in
            HStack { Text(String(format: "%.1f s", t)).foregroundColor(.black).frame(width: 60); TypeAlong(code: PinFix.pin, frozenAt: t) } } }
            .padding(24).background(Color(red: 0.94, green: 0.95, blue: 0.965))
        let rep = NSBitmapImageRep(cgImage: ImageRenderer(content: sheet).cgImage!)
        try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: args[i + 1]))
        exit(0)
    }
    if let i = args.firstIndex(of: "--screens"), i + 1 < args.count {     // renders docs/screens.png
        let steps: [(Step, Int)] = [(.idle, 0), (.search, 2), (.type(PinFix.pin), 0), (.done, 0),
                                    (.choose([Candidate(id: "a", name: "Studio Keyboard")]), 0), (.failed, 0), (.asleep, 0), (.unsupported, 0)]
        let shown = args.contains("--all") ? steps : Array(steps.prefix(4))
        let sheet = VStack(spacing: 8) {
            ForEach(0..<shown.count / 2, id: \.self) { r in
                HStack(spacing: 8) {
                    ForEach(0..<2, id: \.self) { c in
                        MainView(p: { let p = Pairer(); p.step = shown[r * 2 + c].0; p.misses = shown[r * 2 + c].1; p.tries = 1; return p }(), frozenAt: 3.0)
                    }
                }
            }
        }
        let rep = NSBitmapImageRep(cgImage: ImageRenderer(content: sheet).cgImage!)
        try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: args[i + 1]))
        exit(0)
    }

    let app = NSApplication.shared
    app.setActivationPolicy(.regular)
    let delegate = AppDelegate()
    app.delegate = delegate

    let menu = NSMenu(), item = NSMenuItem(), sub = NSMenu()
    sub.addItem(withTitle: L("menu.quit"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    item.submenu = sub; menu.addItem(item); app.mainMenu = menu

    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 540, height: 374),
                          styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
    window.title = "Bluetooth Keyboard A1016"
    window.isReleasedWhenClosed = false
    window.level = .floating
    let pairer = Pairer()
    window.contentView = NSHostingView(rootView: MainView(p: pairer))
    window.center(); window.makeKeyAndOrderFront(nil)
    app.activate(ignoringOtherApps: true)
    if args.contains("--demo") { pairer.step = .type(PinFix.pin) }     // shows the typing animation only
    else { DispatchQueue.main.async { pairer.checkExisting() } }
    withExtendedLifetime(delegate) { app.run() }
}

import SwiftUI

func L(_ key: String) -> String { NSLocalizedString(key, comment: "") }

private let ink = Color(red: 0.16, green: 0.18, blue: 0.22)
private let soft = Color(red: 0.40, green: 0.43, blue: 0.49)
private let blue = Color(red: 0.10, green: 0.42, blue: 0.88)

struct Keycap: View {
    enum Look { case waiting, pressed, passed }
    let label: String
    var wide = false
    var look: Look = .waiting

    private var fill: Color {
        switch look {
        case .waiting: return .white
        case .pressed: return Color(red: 0.36, green: 0.40, blue: 0.47)
        case .passed: return Color(red: 0.80, green: 0.83, blue: 0.87)
        }
    }
    var body: some View {
        let down = look == .pressed
        Text(label).font(.system(size: wide ? 17 : 26, weight: .medium)).foregroundColor(down ? .white : ink)
            .frame(width: wide ? 104 : 48, height: 52)
            .background(RoundedRectangle(cornerRadius: 8).fill(fill)
                .shadow(color: .black.opacity(down ? 0.1 : 0.22), radius: down ? 0.5 : 1.5, y: down ? 0 : 2))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.black.opacity(0.08)))
            .offset(y: down ? 2 : 0)
            .animation(.easeOut(duration: 0.1), value: look)
    }
}

/// Sets a rhythm to type along with. It is not live feedback: until pairing is done the
/// keyboard keeps the digits to itself, so the Mac cannot see individual key presses.
struct TypeAlong: View {
    let code: String
    var frozenAt: Double?           // for rendering screenshots
    @State private var start = Date()

    private static let lead = 1.2, beat = 0.75, hold = 0.4, rest = 2.0

    static func look(_ key: Int, of keys: Int, at t: Double) -> Keycap.Look {
        let time = t.truncatingRemainder(dividingBy: lead + Double(keys) * beat + rest)
        let since = time - lead - Double(key) * beat
        return since < 0 ? .waiting : since < hold ? .pressed : .passed
    }

    var body: some View {
        TimelineView(.periodic(from: start, by: 0.05)) { context in
            let t = frozenAt ?? max(0, context.date.timeIntervalSince(start))
            let keys = code.count + 1
            HStack(spacing: 7) {
                ForEach(Array(code.enumerated()), id: \.offset) { i, digit in
                    Keycap(label: String(digit), look: Self.look(i, of: keys, at: t))
                }
                Keycap(label: "return", wide: true, look: Self.look(keys - 1, of: keys, at: t))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(code.map(String.init).joined(separator: " ") + ", Return"))
    }
}

struct MainView: View {
    @ObservedObject var p: Pairer
    var frozenAt: Double?
    @State private var copied = false

    private var askToToggle: Bool { p.misses >= 2 }
    private var key: String {
        switch p.step {
        case .idle: return "idle"
        case .search: return askToToggle ? "toggle" : "search"
        case .choose: return "choose"
        case .type: return "type"
        case .checking: return "checking"
        case .done: return "done"
        case .asleep: return "asleep"
        case .failed: return "failed"
        case .unsupported: return "unsupported"
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            Text(L(key + ".title")).font(.system(size: 26, weight: .bold)).foregroundColor(ink)
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                .frame(height: 72, alignment: .bottom)
            Text(L(key + ".text")).font(.system(size: 15)).foregroundColor(soft)
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                .frame(height: 44, alignment: .top).padding(.top, 10)
            stage.frame(height: 110)
            Spacer(minLength: 0)
            footer.frame(height: 44)
        }
        .padding(28).frame(width: 540, height: 374)
        .background(Color(red: 0.94, green: 0.95, blue: 0.965))
        .environment(\.colorScheme, .light)
    }

    @ViewBuilder private var stage: some View {
        switch p.step {
        case .type(let code):
            TypeAlong(code: code, frozenAt: frozenAt).id(p.tries)
        case .search where askToToggle:
            HStack(spacing: 14) { toggle(false); Image(systemName: "arrow.right").foregroundColor(soft); toggle(true) }
        case .search, .checking: ProgressView().controlSize(.large)
        case .choose(let list):
            VStack(spacing: 8) {
                ForEach(list.prefix(2)) { c in
                    HStack {
                        Text(c.name).font(.system(size: 14, weight: .medium)).foregroundColor(ink).lineLimit(1)
                        Spacer()
                        link("button.connect") { p.choose(c) }
                    }.padding(.horizontal, 14).frame(width: 380, height: 40)
                        .background(RoundedRectangle(cornerRadius: 8).fill(.white))
                }
            }
        case .done: Image(systemName: "checkmark.circle.fill").font(.system(size: 60)).foregroundColor(.green)
        case .unsupported: Image(systemName: "exclamationmark.triangle").font(.system(size: 54, weight: .light)).foregroundColor(soft)
        default: Image(systemName: "keyboard").font(.system(size: 60, weight: .light)).foregroundColor(soft)
        }
    }

    private func toggle(_ on: Bool) -> some View {
        ZStack(alignment: on ? .trailing : .leading) {
            Capsule().fill(on ? Color.green : Color.black.opacity(0.18)).frame(width: 76, height: 42)
            Circle().fill(.white).frame(width: 34, height: 34).padding(4)
        }.accessibilityHidden(true)
    }

    @ViewBuilder private var footer: some View {
        switch p.step {
        case .idle: button("button.start") { p.start() }
        case .asleep: sides { link("button.another") { p.pairNew() } } main: { button("button.again") { p.start() } }
        case .failed: sides { copyButton } main: { button("button.again") { p.start() } }
        case .unsupported: sides { copyButton } main: { button("button.close") { NSApp.terminate(nil) } }
        case .done: sides { link("button.another") { p.pairNew() } } main: { button("button.close") { NSApp.terminate(nil) } }
        default:
            HStack {
                Text(p.tries > 0 ? String(format: L("attempt"), p.tries) : "").font(.system(size: 13)).foregroundColor(soft)
                Spacer()
                link("button.stop") { p.stop() }
            }
        }
    }

    private var copyButton: some View { link(copied ? "button.copied" : "button.copylog") { p.copyLog(); copied = true } }

    private func sides<A: View, B: View>(@ViewBuilder _ left: () -> A, @ViewBuilder main: () -> B) -> some View {
        HStack { left(); Spacer(); main() }
    }
    private func link(_ key: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(L(key)).font(.system(size: 14)).foregroundColor(blue).contentShape(Rectangle()) }.buttonStyle(.plain)
    }
    private func button(_ key: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(L(key)).font(.system(size: 16, weight: .semibold)).foregroundColor(.white)
                .frame(width: 170, height: 40).background(RoundedRectangle(cornerRadius: 9).fill(blue))
        }.buttonStyle(.plain).keyboardShortcut(.defaultAction)
    }
}

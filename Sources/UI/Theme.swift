import AppKit
import SwiftUI

// MARK: - Colours

extension Color {
    static let paper = adaptive(0xF1EFEA, 0x191817)      // window background
    static let card = adaptive(0xFFFFFF, 0x252422)
    static let ink = adaptive(0x151515, 0xF5F3EF)        // main text and main button
    static let softInk = adaptive(0x66625C, 0xABA69E)    // secondary text
    static let line = adaptive(0xE6E3DD, 0x3A3835)
    static let switchOff = adaptive(0xD9D7D2, 0x4A4844)
    static let switchGreen = Color(hex: 0x34C759)
    static let greenInk = Color(hex: 0x06280F)           // text on green
    static let alarm = Color(hex: 0xFF3B30)

    init(hex: Int) {
        self.init(nsColor: NSColor(hex: hex))
    }

    static func adaptive(_ light: Int, _ dark: Int) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            NSColor(hex: appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light)
        })
    }
}

private extension NSColor {
    convenience init(hex: Int) {
        self.init(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255,
                  green: CGFloat(hex >> 8 & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: 1)
    }
}

// MARK: - Motion

extension Animation {
    static let rise = Animation.timingCurve(0.16, 1, 0.3, 1, duration: 0.55)     // text and rows
    static let wipe = Animation.timingCurve(0.76, 0, 0.24, 1, duration: 0.55)    // full-window changes
    static let sheet = Animation.spring(response: 0.42, dampingFraction: 0.78)
    static let pop = Animation.spring(response: 0.3, dampingFraction: 0.58)
}

private struct StillKey: EnvironmentKey { static let defaultValue = false }

extension EnvironmentValues {
    // Set by the screenshot tool, so pictures show the finished state.
    var still: Bool {
        get { self[StillKey.self] }
        set { self[StillKey.self] = newValue }
    }
}

// True when nothing should move. Follows Reduce Motion in System Settings,
// unless the user chose something else in this app's View menu.
@propertyWrapper
struct Calm: DynamicProperty {
    static let settingKey = "animations"
    @AppStorage(settingKey) private var animations: Bool?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.still) private var still
    var wrappedValue: Bool { still || !(animations ?? !reduceMotion) }
}

// Fades and slides a view up when it first appears.
struct RiseIn: ViewModifier {
    let delay: Double
    @Calm private var calm
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown || calm ? 1 : 0)
            .offset(y: shown || calm ? 0 : 26)
            .onAppear { withAnimation(.rise.delay(delay)) { shown = true } }
    }
}

// Springs a view up to full size when it first appears.
struct PopIn: ViewModifier {
    let delay: Double
    var from = 0.3
    @Calm private var calm
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(shown || calm ? 1 : from)
            .opacity(shown || calm ? 1 : 0)
            .onAppear { withAnimation(.pop.delay(delay)) { shown = true } }
    }
}

extension View {
    func riseIn(_ delay: Double = 0) -> some View { modifier(RiseIn(delay: delay)) }
    func popIn(_ delay: Double = 0, from: Double = 0.3) -> some View { modifier(PopIn(delay: delay, from: from)) }

    func cardStyle(radius: CGFloat = 16) -> some View {
        background(Color.card, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .shadow(color: .black.opacity(0.04), radius: 1, y: 1)
            .shadow(color: .black.opacity(0.09), radius: 18, y: 9)
    }
}

// A big headline whose words rise into place one after another.
struct Headline: View {
    let text: String
    var size: CGFloat = 52
    var color: Color = .ink
    var delay = 0.0

    var body: some View {
        RisingWords(text: text, size: size, color: color, delay: delay)
            .id(text)   // a new headline plays from the start
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(text)
            .accessibilityAddTraits(.isHeader)
    }
}

private struct RisingWords: View {
    let text: String
    let size: CGFloat
    let color: Color
    let delay: Double
    @Calm private var calm
    @State private var shown = false

    var body: some View {
        HStack(spacing: size * 0.2) {
            ForEach(Array(text.split(separator: " ").enumerated()), id: \.offset) { index, word in
                Text(word)
                    .font(.system(size: size, weight: .bold))
                    .tracking(-size * 0.04)
                    .foregroundStyle(color)
                    .fixedSize()
                    .offset(y: shown || calm ? 0 : size * 1.25)
                    .animation(.rise.delay(delay + Double(index) * 0.06), value: shown)
                    .padding(.trailing, 2)
                    .clipped()
            }
        }
        .onAppear { shown = true }
    }
}

// MARK: - Buttons

struct MainButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(Color.paper)
            .padding(.horizontal, 18)
            .frame(height: 36)
            .background(Color.ink, in: Capsule())
            .opacity(isEnabled ? 1 : 0.45)
            .pressEffect(configuration.isPressed)
    }
}

struct QuietButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(Color.ink)
            .padding(.horizontal, 14)
            .frame(height: 32)
            .background(Color.ink.opacity(hovering ? 0.11 : 0.06), in: Capsule())
            .opacity(isEnabled ? 1 : 0.45)
            .pressEffect(configuration.isPressed)
            .onHover { hovering = $0 }
    }
}

private struct PressEffect: ViewModifier {
    let pressed: Bool
    @Calm private var calm

    func body(content: Content) -> some View {
        content
            .contentShape(Capsule())
            .scaleEffect(pressed && !calm ? 0.93 : 1)
            .animation(.spring(response: 0.22, dampingFraction: 0.6), value: pressed)
            .onChange(of: pressed) { _, isDown in
                if isDown { Sounds.play(.press) }
            }
    }
}

private extension View {
    func pressEffect(_ pressed: Bool) -> some View { modifier(PressEffect(pressed: pressed)) }
}

// MARK: - Switch

// The switch from the app's demo video: the knob stretches while it travels.
struct SwitchShape: View {
    let isOn: Bool
    var pressed = false
    var height: CGFloat = 24
    @Calm private var calm

    var body: some View {
        let inset = height * 0.08
        let knob = height - inset * 2
        Capsule()
            .fill(isOn ? Color.switchGreen : Color.switchOff)
            .frame(width: height * 1.7, height: height)
            .overlay(alignment: isOn ? .trailing : .leading) {
                Capsule()
                    .fill(.white)
                    .shadow(color: .black.opacity(0.25), radius: height * 0.06, y: height * 0.04)
                    .frame(width: pressed ? knob * 1.25 : knob, height: knob)
                    .padding(inset)
            }
            .animation(calm ? nil : .spring(response: 0.28, dampingFraction: 0.68), value: isOn)
            .animation(calm ? nil : .easeOut(duration: 0.12), value: pressed)
    }
}

struct StretchSwitch: View {
    let title: String
    @Binding var isOn: Bool
    var height: CGFloat = 24
    var showsTitle = true

    var body: some View {
        Button {
            isOn.toggle()
            Sounds.play(isOn ? .switchOn : .switchOff)
            NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
        } label: {
            if showsTitle { Text(title).font(.system(size: 13)).foregroundStyle(Color.ink) }
        }
        .buttonStyle(Style(isOn: isOn, height: height))
        .accessibilityRepresentation { Toggle(title, isOn: $isOn) }
    }

    private struct Style: ButtonStyle {
        let isOn: Bool
        let height: CGFloat

        func makeBody(configuration: Configuration) -> some View {
            HStack(spacing: 8) {
                configuration.label
                SwitchShape(isOn: isOn, pressed: configuration.isPressed, height: height)
            }
            .contentShape(Rectangle())
        }
    }
}

// MARK: - App icons

struct AppIcon: View {
    let record: PermissionRecord
    var size: CGFloat = 42

    // The demo apps do not exist, so they get drawn icons.
    private static let demoIcons: [String: (symbol: String, top: Int, bottom: Int)] = [
        "com.example.framely": ("record.circle", 0xFF7A59, 0xF2513A),
        "com.example.notely": ("pencil.line", 0x48484D, 0x232326),
        "com.example.tilebar": ("square.grid.2x2.fill", 0xF2C261, 0xE0A038),
        "com.example.papertrail": ("doc.text.fill", 0x5FA8F5, 0x2F76DB)
    ]

    var body: some View {
        Group {
            if let icon = Self.demoIcons[record.appBundleID] {
                RoundedRectangle(cornerRadius: size * 0.23, style: .continuous)
                    .fill(LinearGradient(colors: [Color(hex: icon.top), Color(hex: icon.bottom)], startPoint: .top, endPoint: .bottom))
                    .overlay(Image(systemName: icon.symbol).font(.system(size: size * 0.44, weight: .semibold)).foregroundStyle(.white))
                    .padding(size * 0.06)
            } else if let path = record.appPath {
                Image(nsImage: NSWorkspace.shared.icon(forFile: path)).resizable().interpolation(.high)
            } else {
                Image(systemName: "app.dashed").font(.system(size: size * 0.72, weight: .light)).foregroundStyle(Color.softInk)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

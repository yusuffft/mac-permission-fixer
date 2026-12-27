import SwiftUI

// A drawing of the switch in System Settings, so the user knows what to look for.
struct SettingsPicture<Icon: View, Control: View>: View {
    let title: String
    let appName: String
    @ViewBuilder let icon: Icon
    @ViewBuilder let control: Control

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 15, weight: .bold)).foregroundStyle(Color.ink)
                Text("Privacy & Security").font(.system(size: 12)).foregroundStyle(Color.softInk)
            }
            .padding(.vertical, 14)
            Rectangle().fill(Color.line).frame(height: 1)
            HStack(spacing: 11) {
                icon.frame(width: 34, height: 34)
                Text(appName)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Color.ink)
                    .lineLimit(1)
                Spacer()
                control
            }
            .frame(height: 60)
        }
        .padding(.horizontal, 18)
        .cardStyle()
    }
}

// A switch that is shown being clicked by a pointer. Plays three times, then rests on "on".
struct SwitchLesson: View {
    var height: CGFloat = 26
    @Calm private var calm
    @State private var isOn = false
    @State private var pressed = false
    @State private var pointerIsNear = false

    var body: some View {
        SwitchShape(isOn: isOn || calm, pressed: pressed, height: height)
            .overlay(alignment: .center) {
                if !calm {
                    Image(systemName: "cursorarrow")
                        .font(.system(size: 24, weight: .medium))
                        .foregroundStyle(.black)
                        .shadow(color: .white, radius: 0.5)
                        .shadow(color: .white, radius: 0.5)
                        .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
                        .scaleEffect(pressed ? 0.84 : 1, anchor: .topLeading)
                        .offset(x: pointerIsNear ? 10 : 70, y: pointerIsNear ? 12 : 84)
                        .opacity(pointerIsNear ? 1 : 0)
                }
            }
            .task { await play() }
            .accessibilityHidden(true)
    }

    private func play() async {
        guard !calm else { return }
        do {
            for round in 0..<3 {
                try await Task.sleep(for: .milliseconds(round == 0 ? 900 : 1900))
                if isOn { isOn = false }
                withAnimation(.wipe) { pointerIsNear = true }
                try await Task.sleep(for: .milliseconds(620))
                withAnimation(.easeOut(duration: 0.1)) { pressed = true }
                try await Task.sleep(for: .milliseconds(120))
                isOn = true
                withAnimation(.pop) { pressed = false }
                try await Task.sleep(for: .milliseconds(650))
                withAnimation(.wipe) { pointerIsNear = false }
            }
        } catch {}   // the view went away
    }
}

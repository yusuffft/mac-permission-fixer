import SwiftUI

struct RootView: View {
    @EnvironmentObject var appState: AppState
    @Calm private var calm

    var body: some View {
        GeometryReader { window in
            content(windowHeight: window.size.height)
        }
        .ignoresSafeArea()
    }

    private func content(windowHeight: CGFloat) -> some View {
        ZStack {
            Color.paper

            Group {
                if appState.canScan { ResultsView() } else { WelcomeView() }
            }
            .scaleEffect(appState.showFixSheet && !calm ? 1.05 : 1)
            .disabled(appState.showFixSheet)
            .accessibilityHidden(appState.showFixSheet || appState.isScanning)

            if appState.showFixSheet, let record = appState.selectedRecord {
                Color.black.opacity(0.28)
                    .transition(.opacity)
                    .accessibilityHidden(true)
                FixView(record: record)
                    .padding(20)
                    .geometryGroup()   // text and background slide as one piece
                    .transition(calm ? AnyTransition.opacity : AnyTransition(SlideUp(distance: windowHeight)))
                    .zIndex(1)
            }

            if appState.isScanning {
                ScanView()
                    .transition(calm ? AnyTransition.opacity : AnyTransition(CircleWipe()))
                    .zIndex(2)
            }
        }
        .animation(calm ? .easeOut(duration: 0.15) : .sheet, value: appState.showFixSheet)
        .animation(calm ? .easeOut(duration: 0.15) : .wipe, value: appState.isScanning)
        .animation(.easeOut(duration: 0.25), value: appState.canScan)
        .onChange(of: appState.isScanning) { _, scanning in
            if scanning { Sounds.play(.sweep) }
        }
    }
}

// Fills the window while permissions are being read and compared.
struct ScanView: View {
    var body: some View {
        ZStack {
            Color.switchGreen
            VStack(spacing: 34) {
                Headline(text: "Checking every app.", color: .greenInk)
                ScanningDots()
                    .frame(width: 176, height: 176)
                    .padding(24)
                    .background(.white, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .shadow(color: Color(hex: 0x00320F).opacity(0.25), radius: 26, y: 14)
                    .popIn(0.1, from: 0.7)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Checking permissions, please wait")
    }
}

// MARK: - Transitions

// SwiftUI turns moving transitions into fades when Reduce Motion is on. These say they have no motion,
// because Calm already decides that, and the user may have chosen animations for this app.
private struct CircleWipe: Transition {
    static let properties = TransitionProperties(hasMotion: false)

    func body(content: Content, phase: TransitionPhase) -> some View {
        content.clipShape(
            CircleShape(progress: phase == .identity ? 1 : phase == .willAppear ? 0 : 2),
            style: FillStyle(eoFill: true)
        )
    }
}

private struct SlideUp: Transition {
    static let properties = TransitionProperties(hasMotion: false)
    let distance: CGFloat

    func body(content: Content, phase: TransitionPhase) -> some View {
        content.offset(y: phase.isIdentity ? 0 : distance)
    }
}

struct Stamp: Transition {
    static let properties = TransitionProperties(hasMotion: false)

    func body(content: Content, phase: TransitionPhase) -> some View {
        content.scaleEffect(phase.isIdentity ? 1 : 1.9).opacity(phase.isIdentity ? 1 : 0)
    }
}

// From 0 to 1 a circle grows until it covers everything.
// From 1 to 2 a hole grows in the middle and shows what is behind.
private struct CircleShape: Shape {
    var progress: CGFloat
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let isHole = progress > 1
        let radius = hypot(rect.width, rect.height) / 2 * (isHole ? progress - 1 : progress)
        var path = isHole ? Path(rect) : Path()
        path.addEllipse(in: CGRect(x: rect.midX - radius, y: rect.midY - radius, width: radius * 2, height: radius * 2))
        return path
    }
}

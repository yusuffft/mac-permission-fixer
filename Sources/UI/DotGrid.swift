import SwiftUI

// 64 dots made from a signature. Give it a second pattern to mark the differences in red.
struct DotGrid: View {
    let dots: [Bool]
    var comparedWith: [Bool]?
    var delay = 0.0
    var dotSize: CGFloat = 10
    @Calm private var calm
    @State private var shown = false

    var body: some View {
        Grid(horizontalSpacing: dotSize * 0.62, verticalSpacing: dotSize * 0.62) {
            ForEach(0..<Fingerprint.side, id: \.self) { row in
                GridRow {
                    ForEach(0..<Fingerprint.side, id: \.self) { column in
                        dot(row * Fingerprint.side + column, wave: Double(row + column) * 0.022)
                    }
                }
            }
        }
        .onAppear { shown = true }
        .accessibilityHidden(true)
    }

    private func dot(_ index: Int, wave: Double) -> some View {
        let differs = comparedWith.map { $0[index] != dots[index] }
        return Circle()
            .fill(color(isOn: dots[index], differs: differs))
            .frame(width: dotSize, height: dotSize)
            .scaleEffect(shown || calm ? (differs == true ? 1.12 : 1) : 0)
            .animation(calm ? nil : .pop.delay(delay + wave), value: shown)
            .animation(calm ? nil : .pop.delay(wave), value: comparedWith)
    }

    // Always on a white card, so these colours do not change in dark mode.
    private func color(isOn: Bool, differs: Bool?) -> Color {
        switch differs {
        case true?:  return .alarm
        case false?: return Color(hex: 0xDEDBD5)
        case nil:    return Color(hex: isOn ? 0x151515 : 0xE7E5E0)
        }
    }
}

// The same grid, with a wave running through it while the app is scanning.
struct ScanningDots: View {
    @Calm private var calm

    var body: some View {
        TimelineView(.animation(paused: calm)) { timeline in
            Canvas { context, size in
                let time = calm ? 0.4 : timeline.date.timeIntervalSinceReferenceDate
                let step = size.width / CGFloat(Fingerprint.side)
                for row in 0..<Fingerprint.side {
                    for column in 0..<Fingerprint.side {
                        let wave = pow(max(0, sin(time * 6 - Double(row + column) * 0.42)), 2)
                        let radius = step * (0.2 + 0.14 * wave)
                        let centre = CGPoint(x: step * (CGFloat(column) + 0.5), y: step * (CGFloat(row) + 0.5))
                        let circle = Path(ellipseIn: CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2))
                        context.fill(circle, with: .color(Color(hex: 0xE7E5E0)))
                        context.fill(circle, with: .color(Color(hex: 0x151515).opacity(wave)))
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }
}

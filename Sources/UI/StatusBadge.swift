import SwiftUI

struct StatusBadge: View {
    let status: PermissionStatus

    var body: some View {
        Text(status.accessibilityLabel)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 10)
            .frame(height: 25)
            .background(color.opacity(0.13), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .fixedSize()
            .accessibilityLabel("\(status.accessibilityLabel) status")
    }

    private var color: Color {
        switch status {
        case .broken:     return .adaptive(0xD70015, 0xFF6961)
        case .notSure:    return .adaptive(0xA84B00, 0xFFB340)
        case .appMissing: return .adaptive(0x8944AB, 0xDA8FFF)
        case .off:        return .softInk
        case .working:    return .adaptive(0x1B7A36, 0x4CD964)
        }
    }
}

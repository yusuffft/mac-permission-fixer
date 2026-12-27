import SwiftUI

struct StatusBadge: View {
    let status: PermissionStatus

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.caption)
                .foregroundColor(color)
                .accessibilityHidden(true)
            Text(label)
                .font(.caption)
                .fontWeight(.medium)
                .foregroundColor(color)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(color.opacity(0.12))
        .background(Color(NSColor.controlBackgroundColor))  // stays readable on a selected row
        .cornerRadius(6)
        .accessibilityLabel("\(label) status")
        .accessibilityValue(accessibilityDescription)
    }

    private var icon: String {
        switch status {
        case .broken:     return "xmark.circle.fill"
        case .notSure:    return "questionmark.circle.fill"
        case .appMissing: return "exclamationmark.triangle.fill"
        case .off:        return "minus.circle"
        case .working:    return "checkmark.circle.fill"
        }
    }

    private var color: Color {
        switch status {
        case .broken:     return .red
        case .notSure:    return .orange
        case .appMissing: return .purple
        case .off:        return Color(NSColor.secondaryLabelColor)
        case .working:    return .green
        }
    }

    private var label: String {
        switch status {
        case .broken:     return "Broken"
        case .notSure:    return "Not Sure"
        case .appMissing: return "App Missing"
        case .off:        return "Off"
        case .working:    return "Working"
        }
    }

    private var accessibilityDescription: String {
        switch status {
        case .broken:     return "Permission is broken and needs to be reset"
        case .notSure:    return "Permission status is uncertain"
        case .appMissing: return "App is no longer installed"
        case .off:        return "Permission is turned off"
        case .working:    return "Permission is working correctly"
        }
    }
}

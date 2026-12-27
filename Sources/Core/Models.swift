import Foundation

// The six TCC services we support, mapped to their TCC.db string identifiers
enum TCCService: String, Hashable, Sendable {
    case screenCapture    = "kTCCServiceScreenCapture"
    case accessibility    = "kTCCServiceAccessibility"
    case listenEvent      = "kTCCServiceListenEvent"
    case allFiles         = "kTCCServiceSystemPolicyAllFiles"
    case camera           = "kTCCServiceCamera"
    case microphone       = "kTCCServiceMicrophone"

    var displayName: String {
        switch self {
        case .screenCapture: return "Screen Recording"
        case .accessibility: return "Accessibility"
        case .listenEvent:   return "Input Monitoring"
        case .allFiles:      return "Full Disk Access"
        case .camera:        return "Camera"
        case .microphone:    return "Microphone"
        }
    }

    // What System Settings calls the page for this permission. Two differ from the usual name.
    var settingsPageName: String {
        settingsPageName(onMacOS: ProcessInfo.processInfo.operatingSystemVersion.majorVersion)
    }

    func settingsPageName(onMacOS version: Int) -> String {
        switch self {
        case .screenCapture: return "Screen & System Audio Recording"
        case .accessibility where version >= 27: return "Device Control and Data Access"
        default: return displayName
        }
    }

    var tccutilName: String {
        switch self {
        case .screenCapture: return "ScreenCapture"
        case .accessibility: return "Accessibility"
        case .listenEvent:   return "ListenEvent"
        case .allFiles:      return "SystemPolicyAllFiles"
        case .camera:        return "Camera"
        case .microphone:    return "Microphone"
        }
    }

    var settingsURLAnchor: String {
        switch self {
        case .screenCapture: return "Privacy_ScreenCapture"
        case .accessibility: return "Privacy_Accessibility"
        case .listenEvent:   return "Privacy_ListenEvent"
        case .allFiles:      return "Privacy_AllFiles"
        case .camera:        return "Privacy_Camera"
        case .microphone:    return "Privacy_Microphone"
        }
    }

    var settingsURL: URL? {
        URL(string: "x-apple.systempreferences:com.apple.preference.security?\(settingsURLAnchor)")
    }
}

// Status of a single permission entry
enum PermissionStatus: Equatable {
    case working     // Authorized and signature still matches
    case broken      // Authorized but signature no longer matches
    case off         // Denied or never requested
    case appMissing  // Authorized but app binary not found on disk
    case notSure     // Ambiguous (NULL csreq, auth_value=3, etc.)
}

// A raw row from TCC.db access table
struct TCCRow: Equatable {
    let service: String
    let client: String
    let clientType: Int   // 0 = bundle ID, 1 = absolute path
    let authValue: Int    // 0=denied, 1=unknown, 2=allowed, 3=limited
    let csreq: Data?      // serialized SecRequirement blob, may be nil
    let source: TCCSource
}

enum TCCSource {
    case user
    case system
}

// A fully classified permission record shown in the UI
struct PermissionRecord: Identifiable, Equatable {
    let id: UUID
    let service: TCCService
    let appBundleID: String
    let appName: String
    let appPath: String?
    let status: PermissionStatus
    let explanation: String
    let canRepair: Bool
    // Only set for broken permissions, to show what changed.
    var savedRule: Data? = nil     // the signature rule macOS stored with the approval
    var currentRule: Data? = nil   // the rule the installed app has now

    static func == (lhs: PermissionRecord, rhs: PermissionRecord) -> Bool {
        lhs.id == rhs.id
    }
}

extension PermissionStatus {
    // Sort priority: Broken first, then NotSure, AppMissing, Off, Working last
    var sortOrder: Int {
        switch self {
        case .broken:     return 0
        case .notSure:    return 1
        case .appMissing: return 2
        case .off:        return 3
        case .working:    return 4
        }
    }

    // Announced by VoiceOver for each row in the results list.
    var accessibilityLabel: String {
        switch self {
        case .broken:     return "Broken"
        case .notSure:    return "Not Sure"
        case .appMissing: return "App Missing"
        case .off:        return "Off"
        case .working:    return "Working"
        }
    }
}

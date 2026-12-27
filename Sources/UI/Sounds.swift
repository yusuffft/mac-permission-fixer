import AppKit

enum SoundEffect: String, CaseIterable {
    case switchOn = "switch-on"
    case switchOff = "switch-off"
    case press, stamp, tick, sweep, success
}

@MainActor
enum Sounds {
    static let settingKey = "soundEffects"

    private static let loaded: [SoundEffect: NSSound] = {
        var sounds: [SoundEffect: NSSound] = [:]
        for effect in SoundEffect.allCases {
            if let url = Bundle.main.url(forResource: effect.rawValue, withExtension: "wav", subdirectory: "Sounds") {
                sounds[effect] = NSSound(contentsOf: url, byReference: false)
            }
        }
        return sounds
    }()

    // Off when the user turned it off here, or turned off interface sounds in System Settings.
    private static var enabled: Bool {
        let defaults = UserDefaults.standard
        let here = defaults.object(forKey: settingKey) as? Bool ?? true
        let system = defaults.object(forKey: "com.apple.sound.uiaudio.enabled") as? Bool ?? true
        return here && system
    }

    static func play(_ effect: SoundEffect) {
        guard enabled, let sound = loaded[effect] else { return }
        sound.stop()
        sound.play()
    }
}

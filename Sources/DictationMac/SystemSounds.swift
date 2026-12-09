import AppKit
import DictationCore

public final class SystemSounds: SoundPlaying {
    private static let startName = "Tink"
    private static let stopName = "Pop"
    private static let errorName = "Basso"

    public init() {}

    public func play(_ cue: SoundCue) {
        guard let sound = NSSound(named: Self.name(for: cue)) else { return }
        sound.stop()
        sound.play()
    }

    private static func name(for cue: SoundCue) -> String {
        switch cue {
        case .start: return startName
        case .stop: return stopName
        case .error: return errorName
        }
    }
}

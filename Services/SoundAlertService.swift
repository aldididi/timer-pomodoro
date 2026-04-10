import AppKit
import Foundation

final class SoundAlertService {
    static let shared = SoundAlertService()

    private init() {}

    func playCompletionSoundIfEnabled(_ isEnabled: Bool) {
        guard isEnabled else { return }
        if let sound = NSSound(named: "Funk") {
            sound.play()
            return
        }
        NSSound.beep()
    }
}

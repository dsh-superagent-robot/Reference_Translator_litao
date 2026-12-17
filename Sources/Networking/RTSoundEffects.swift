// Architecture: ModelViewUpdate
// Layer: Data
import Foundation
import AudioToolbox

enum RTSoundEffects {
    static func rtPlayTranslationSuccess() {
        AudioServicesPlaySystemSound(1057)
    }

    static func rtPlayTap() {
        AudioServicesPlaySystemSound(1104)
    }
}

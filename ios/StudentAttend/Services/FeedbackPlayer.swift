import AudioToolbox
import Foundation

enum FeedbackPlayer {
    static func playSuccess() {
        AudioServicesPlaySystemSound(1057)
    }

    static func playDuplicate() {
        AudioServicesPlaySystemSound(1053)
    }

    static func playUnknown() {
        AudioServicesPlaySystemSound(1053)
        AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
    }
}

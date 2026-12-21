// A press's sound (PBI-011): the icon's own file, rendered by core from the kit as the web renders it (PBI-030), played
// by AVAudioPlayer. Quiet by default: no player is made and no file is read until an icon with sound on is pressed.
// On iOS an app that left its audio session alone gets `.ambient`, which respects the silent switch and doesn't stop
// the user's music; an app that set its own category keeps it.

import AVFoundation
import Foundation

/// Used from the main thread, where a press happens.
final class SoundPlayer {
    static let shared = SoundPlayer()

    /// Each icon's player, made the first time it sounds.
    private(set) var players: [String: AVAudioPlayer] = [:]
    private var sessionChecked = false

    /// How many players have been made: none until a sound plays.
    var made: Int { players.count }

    /// Plays an icon's press, from the start, heard from where it is on the screen (-0.6 to 0.6).
    func play(_ icon: IconData, pan: Float) {
        checkSession()
        guard let player = player(for: icon) else { return }
        player.pan = max(-1, min(1, pan))
        player.currentTime = 0
        player.play()
    }

    private func player(for icon: IconData) -> AVAudioPlayer? {
        if let p = players[icon.id] { return p }
        guard let url = IconLibrary.shared.soundURL(icon), let p = try? AVAudioPlayer(contentsOf: url) else { return nil }
        p.prepareToPlay()
        players[icon.id] = p
        return p
    }

    private func checkSession() {
        guard !sessionChecked else { return }
        sessionChecked = true
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        if session.category == .soloAmbient {
            try? session.setCategory(.ambient)
        }
        #endif
    }
}

/// Where an icon is on the screen, as its sound's pan: a little left on the left (-0.6 at the edge), a little right on
/// the right, as the web's panFor.
func panFor(midX: CGFloat, width: CGFloat) -> Float {
    guard width > 0 else { return 0 }
    return Float(max(-1, min(1, (midX / width) * 2 - 1)) * 0.6)
}

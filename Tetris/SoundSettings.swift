import AVFoundation
import SwiftUI

enum SoundPreferences {
    static let enabledKey = "soundEffectsEnabled"
    static let volumeKey = "soundEffectsVolume"

    static var isEnabled: Bool {
        UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true
    }

    static var volume: Float {
        guard UserDefaults.standard.object(forKey: volumeKey) != nil else { return 0.7 }
        return Float(UserDefaults.standard.double(forKey: volumeKey))
    }
}

@MainActor
final class LineClearSoundPlayer {
    static let shared = LineClearSoundPlayer()

    private var players: [Int: AVAudioPlayer] = [:]

    private init() {
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default)
        #endif
        for lineCount in 1...4 {
            guard let url = Bundle.main.url(
                forResource: "line-clear-\(lineCount)",
                withExtension: "wav",
                subdirectory: "Sounds"
            ) ?? Bundle.main.url(forResource: "line-clear-\(lineCount)", withExtension: "wav"),
                  let player = try? AVAudioPlayer(contentsOf: url) else { continue }
            player.prepareToPlay()
            players[lineCount] = player
        }
    }

    func play(lines: Int, preview: Bool = false) {
        guard (preview || SoundPreferences.isEnabled),
              let player = players[min(max(lines, 1), 4)] else { return }
        player.volume = SoundPreferences.volume
        player.currentTime = 0
        player.play()
    }

    func previewProgression() {
        Task { @MainActor in
            for lineCount in 1...4 {
                play(lines: lineCount, preview: true)
                try? await Task.sleep(for: .milliseconds(650))
            }
        }
    }
}

struct SoundSettingsView: View {
    @AppStorage(SoundPreferences.enabledKey) private var soundEnabled = true
    @AppStorage(SoundPreferences.volumeKey) private var soundVolume = 0.7

    var body: some View {
        Form {
            Section("Audio") {
                Toggle("Effets sonores", isOn: $soundEnabled)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Volume")
                    HStack {
                        Image(systemName: "speaker.fill")
                        Slider(value: $soundVolume, in: 0...1)
                        Image(systemName: "speaker.wave.3.fill")
                    }
                }
                .disabled(!soundEnabled)

                VStack(alignment: .leading, spacing: 10) {
                    LabeledContent("Style", value: "Arcade rétro")

                    Text("Le son devient plus riche lorsque plusieurs lignes sont effacées simultanément.")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Button {
                        LineClearSoundPlayer.shared.previewProgression()
                    } label: {
                        Label("Écouter les 4 variantes", systemImage: "play.fill")
                    }
                    .buttonStyle(.bordered)
                    .disabled(!soundEnabled)
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Réglages")
        #if os(macOS)
        .frame(width: 440, height: 320)
        #endif
    }
}

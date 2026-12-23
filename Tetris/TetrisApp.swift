import SwiftUI

@main
struct TetrisApp: App {
    var body: some Scene {
        #if os(macOS)
        WindowGroup("Tetris") {
            ContentView()
        }
        .windowResizability(.contentSize)

        Settings {
            SoundSettingsView()
        }
        #else
        WindowGroup("Tetris") {
            ContentView()
        }
        #endif
    }
}

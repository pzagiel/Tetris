import SwiftUI

@main
struct TetrisApp: App {
    var body: some Scene {
        WindowGroup("Tetris") {
            ContentView()
        }
        #if os(macOS)
        .windowResizability(.contentSize)
        #endif
    }
}

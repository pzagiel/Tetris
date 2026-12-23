import SwiftUI

struct ContentView: View {
    @StateObject private var game = TetrisGame()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            #if os(macOS)
            DesktopLayout(game: game)
            #else
            PhoneLayout(game: game)
            #endif
        }
        // Met la partie en pause quand l'app passe en arrière-plan.
        .onChange(of: scenePhase) { _, phase in
            if phase != .active, game.state == .playing { game.togglePause() }
        }
    }
}

// MARK: - Mise en page Mac

struct DesktopLayout: View {
    @ObservedObject var game: TetrisGame
    @FocusState private var focused: Bool
    private let cell: CGFloat = 28

    var body: some View {
        HStack(alignment: .top, spacing: 24) {
            BoardView(game: game, cell: cell)
            sidePanel
        }
        .padding(24)
        .background(Color(white: 0.09))
        .gameKeyboard(game, focus: $focused)
    }

    private var sidePanel: some View {
        VStack(alignment: .leading, spacing: 16) {
            panel("SUIVANTE") { PiecePreview(kind: game.next, cell: 20) }
            panel("RÉSERVE") { PiecePreview(kind: game.held, cell: 20) }

            VStack(alignment: .leading, spacing: 10) {
                stat("SCORE", game.score)
                stat("LIGNES", game.lines)
                stat("NIVEAU", game.level)
                stat("MEILLEUR", game.bestScore)
            }

            Spacer(minLength: 0)

            VStack(alignment: .leading, spacing: 8) {
                Button(game.state == .playing || game.state == .paused ? "Recommencer" : "Nouvelle partie") {
                    game.newGame(); focused = true
                }
                Button(game.state == .paused ? "Reprendre" : "Pause") {
                    game.togglePause(); focused = true
                }
                .disabled(game.state == .ready || game.state == .gameOver)
            }

            Text("← → déplacer\n↑ / X tourner  ·  Z inverse\n↓ descente douce\nEspace chute\nC réserve  ·  P pause")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.55))
        }
        .frame(width: 160, height: cell * CGFloat(TetrisGame.rows), alignment: .topLeading)
    }

    private func panel<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption.bold()).foregroundStyle(.white.opacity(0.6))
            content()
                .frame(width: 112, height: 70)
                .background(Color(white: 0.04), in: RoundedRectangle(cornerRadius: 8))
        }
    }

    private func stat(_ title: String, _ value: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.caption.bold()).foregroundStyle(.white.opacity(0.6))
            Text("\(value)").font(.system(size: 22, weight: .bold, design: .monospaced))
                .foregroundStyle(.white)
        }
    }
}

#Preview {
    ContentView()
}

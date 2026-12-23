import SwiftUI

// MARK: - Mise en page iPhone (et iPad)

struct PhoneLayout: View {
    @ObservedObject var game: TetrisGame
    @FocusState private var focused: Bool
    @State private var dragSteps = 0
    @State private var showsSettings = false

    private let headerHeight: CGFloat = 64
    private let controlsHeight: CGFloat = 138
    private let spacing: CGFloat = 10

    var body: some View {
        GeometryReader { geo in
            let availableHeight = geo.size.height - headerHeight - controlsHeight - spacing * 2 - 8
            let availableWidth = geo.size.width - 24
            let cell = max(10, floor(min(availableWidth / CGFloat(TetrisGame.columns),
                                         availableHeight / CGFloat(TetrisGame.rows))))

            VStack(spacing: spacing) {
                header
                    .frame(height: headerHeight)

                BoardView(game: game, cell: cell)
                    .contentShape(Rectangle())
                    .onTapGesture { boardTapped() }
                    .gesture(boardDrag(cell: cell))

                TouchControls(game: game)
                    .frame(height: controlsHeight)
            }
            .padding(.horizontal, 12)
            .padding(.top, 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Color(white: 0.09).ignoresSafeArea())
        .gameKeyboard(game, focus: $focused)
        .sheet(isPresented: $showsSettings) {
            NavigationStack {
                SoundSettingsView()
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("OK") { showsSettings = false }
                        }
                    }
            }
        }
    }

    // MARK: En-tête

    private var header: some View {
        HStack(spacing: 10) {
            labeled("SUIVANTE") { PiecePreview(kind: game.next, cell: 14) }
            labeled("RÉSERVE") { PiecePreview(kind: game.held, cell: 14) }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 2) {
                Text("SCORE").font(.caption2.bold()).foregroundStyle(.white.opacity(0.6))
                Text("\(game.score)")
                    .font(.system(size: 24, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white)
                Text("Lignes \(game.lines) · Niv. \(game.level)")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.7))
            }
            Button {
                showsSettings = true
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.title3)
                    .foregroundStyle(.white.opacity(0.8))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Réglages")
        }
    }

    private func labeled<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption2.bold()).foregroundStyle(.white.opacity(0.6))
            content()
                .frame(width: 70, height: 44)
                .background(Color(white: 0.04), in: RoundedRectangle(cornerRadius: 8))
        }
    }

    // MARK: Gestes sur le plateau

    private func boardTapped() {
        switch game.state {
        case .ready, .gameOver: game.newGame()
        case .paused: game.togglePause()
        case .playing: game.rotate()
        }
    }

    /// Glisser horizontalement déplace la pièce, glisser vers le bas rapidement la fait tomber.
    private func boardDrag(cell: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { value in
                let steps = Int(value.translation.width / cell)
                while dragSteps < steps { game.moveRight(); dragSteps += 1 }
                while dragSteps > steps { game.moveLeft(); dragSteps -= 1 }
            }
            .onEnded { value in
                if value.translation.height > 120, abs(value.translation.width) < 60 {
                    game.hardDrop()
                }
                dragSteps = 0
            }
    }
}

// MARK: - Boutons tactiles

struct TouchControls: View {
    @ObservedObject var game: TetrisGame

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                RepeatButton(systemName: "arrow.left") { game.moveLeft() }
                RepeatButton(systemName: "arrow.down") { game.softDrop() }
                RepeatButton(systemName: "arrow.right") { game.moveRight() }
            }
            HStack(spacing: 10) {
                RepeatButton(systemName: "arrow.clockwise", repeats: false) { game.rotate() }
                RepeatButton(systemName: "arrow.down.to.line", repeats: false) { game.hardDrop() }
                RepeatButton(systemName: "arrow.left.arrow.right", repeats: false) { game.hold() }
                RepeatButton(systemName: game.state == .paused ? "play.fill" : "pause.fill",
                             repeats: false) { game.togglePause() }
                RepeatButton(systemName: "arrow.counterclockwise", repeats: false) { game.newGame() }
            }
        }
    }
}

/// Bouton qui répète son action tant qu'on le maintient appuyé.
struct RepeatButton: View {
    let systemName: String
    var repeats = true
    let action: () -> Void

    @State private var pressed = false
    @State private var task: Task<Void, Never>?

    var body: some View {
        Image(systemName: systemName)
            .font(.title2.weight(.bold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 58)
            .background(Color.white.opacity(pressed ? 0.30 : 0.12), in: RoundedRectangle(cornerRadius: 14))
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        guard !pressed else { return }
                        pressed = true
                        action()
                        if repeats {
                            task = Task { @MainActor in
                                try? await Task.sleep(nanoseconds: 300_000_000)
                                while !Task.isCancelled {
                                    action()
                                    try? await Task.sleep(nanoseconds: 70_000_000)
                                }
                            }
                        }
                    }
                    .onEnded { _ in
                        pressed = false
                        task?.cancel()
                        task = nil
                    }
            )
    }
}

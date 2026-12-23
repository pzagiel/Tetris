import SwiftUI

// MARK: - Dessin partagé (Mac + iPhone)

func drawCell(_ context: GraphicsContext, x: CGFloat, y: CGFloat, size: CGFloat, color: Color) {
    let rect = CGRect(x: x + 1, y: y + 1, width: size - 2, height: size - 2)
    let radius = max(2, size / 7)
    context.fill(Path(roundedRect: rect, cornerRadius: radius), with: .color(color))
    let highlight = CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height * 0.4)
    context.fill(Path(roundedRect: highlight, cornerRadius: radius), with: .color(.white.opacity(0.22)))
}

struct BoardView: View {
    @ObservedObject var game: TetrisGame
    let cell: CGFloat

    var body: some View {
        ZStack {
            Canvas { context, size in
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(white: 0.04)))
                for r in 0...TetrisGame.rows {
                    var line = Path()
                    line.move(to: CGPoint(x: 0, y: CGFloat(r) * cell))
                    line.addLine(to: CGPoint(x: size.width, y: CGFloat(r) * cell))
                    context.stroke(line, with: .color(.white.opacity(0.05)), lineWidth: 0.5)
                }
                for c in 0...TetrisGame.columns {
                    var line = Path()
                    line.move(to: CGPoint(x: CGFloat(c) * cell, y: 0))
                    line.addLine(to: CGPoint(x: CGFloat(c) * cell, y: size.height))
                    context.stroke(line, with: .color(.white.opacity(0.05)), lineWidth: 0.5)
                }

                for r in 0..<TetrisGame.rows {
                    for c in 0..<TetrisGame.columns {
                        if let kind = game.board[r][c] {
                            drawCell(context, x: CGFloat(c) * cell, y: CGFloat(r) * cell,
                                     size: cell, color: kind.color)
                        }
                    }
                }

                if game.state == .playing, let ghost = game.ghost {
                    for (r, c) in ghost.blocks where r >= 0 {
                        let rect = CGRect(x: CGFloat(c) * cell + 2, y: CGFloat(r) * cell + 2,
                                          width: cell - 4, height: cell - 4)
                        context.stroke(Path(roundedRect: rect, cornerRadius: 3),
                                       with: .color(ghost.kind.color.opacity(0.5)), lineWidth: 1.5)
                    }
                }

                if let piece = game.current {
                    for (r, c) in piece.blocks where r >= 0 {
                        drawCell(context, x: CGFloat(c) * cell, y: CGFloat(r) * cell,
                                 size: cell, color: piece.kind.color)
                    }
                }
            }
            .frame(width: cell * CGFloat(TetrisGame.columns),
                   height: cell * CGFloat(TetrisGame.rows))
            .overlay(Rectangle().stroke(Color.white.opacity(0.25), lineWidth: 2))

            overlayMessage
        }
    }

    @ViewBuilder
    private var overlayMessage: some View {
        #if os(iOS)
        let start = "Touche le plateau\npour commencer"
        let again = "Touche le plateau\npour rejouer"
        let resume = "Touche le plateau\npour reprendre"
        #else
        let start = "Appuie sur Entrée\npour commencer"
        let again = "Entrée pour rejouer"
        let resume = "Appuie sur P pour reprendre"
        #endif
        switch game.state {
        case .ready:
            MessageCard(title: "TETRIS", subtitle: start)
        case .paused:
            MessageCard(title: "PAUSE", subtitle: resume)
        case .gameOver:
            MessageCard(title: "PARTIE TERMINÉE", subtitle: "Score : \(game.score)\n\(again)")
        case .playing:
            EmptyView()
        }
    }
}

struct MessageCard: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(spacing: 8) {
            Text(title).font(.system(size: 24, weight: .heavy, design: .rounded))
            Text(subtitle).font(.callout).multilineTextAlignment(.center)
        }
        .foregroundStyle(.white)
        .padding(20)
        .background(.black.opacity(0.8), in: RoundedRectangle(cornerRadius: 12))
    }
}

struct PiecePreview: View {
    let kind: TetrominoKind?
    let cell: CGFloat

    var body: some View {
        Canvas { context, size in
            guard let kind else { return }
            let cells = kind.baseCells
            let minR = cells.map { $0.0 }.min()!, maxR = cells.map { $0.0 }.max()!
            let minC = cells.map { $0.1 }.min()!, maxC = cells.map { $0.1 }.max()!
            let w = CGFloat(maxC - minC + 1) * cell, h = CGFloat(maxR - minR + 1) * cell
            let ox = (size.width - w) / 2, oy = (size.height - h) / 2
            for (r, c) in cells {
                drawCell(context, x: ox + CGFloat(c - minC) * cell, y: oy + CGFloat(r - minR) * cell,
                         size: cell, color: kind.color)
            }
        }
    }
}

// MARK: - Clavier (Mac, iPad, clavier externe)

@MainActor
func handleKey(_ press: KeyPress, game: TetrisGame) -> KeyPress.Result {
    switch press.key {
    case .leftArrow:  game.moveLeft(); return .handled
    case .rightArrow: game.moveRight(); return .handled
    case .downArrow:  game.softDrop(); return .handled
    case .upArrow:    game.rotate(clockwise: true); return .handled
    case .space:
        if press.phase == .down { game.hardDrop() }
        return .handled
    case .return:
        if press.phase == .down, game.state == .ready || game.state == .gameOver { game.newGame() }
        return .handled
    default:
        break
    }
    switch press.characters.lowercased() {
    case "x": game.rotate(clockwise: true); return .handled
    case "z": game.rotate(clockwise: false); return .handled
    case "c": game.hold(); return .handled
    case "p":
        if press.phase == .down { game.togglePause() }
        return .handled
    default:
        return .ignored
    }
}

extension View {
    @MainActor
    func gameKeyboard(_ game: TetrisGame, focus: FocusState<Bool>.Binding) -> some View {
        self
            .focusable()
            .focused(focus)
            .focusEffectDisabled()
            .onAppear { focus.wrappedValue = true }
            .onKeyPress { press in handleKey(press, game: game) }
    }
}

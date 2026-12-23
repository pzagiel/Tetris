import SwiftUI

// MARK: - Pièces

enum TetrominoKind: Int, CaseIterable {
    case i, o, t, s, z, j, l

    var color: Color {
        switch self {
        case .i: return Color(red: 0.00, green: 0.80, blue: 0.90)
        case .o: return Color(red: 0.98, green: 0.84, blue: 0.10)
        case .t: return Color(red: 0.68, green: 0.30, blue: 0.85)
        case .s: return Color(red: 0.30, green: 0.80, blue: 0.30)
        case .z: return Color(red: 0.92, green: 0.25, blue: 0.25)
        case .j: return Color(red: 0.20, green: 0.40, blue: 0.95)
        case .l: return Color(red: 0.98, green: 0.58, blue: 0.10)
        }
    }

    /// Taille de la boîte de rotation.
    var boxSize: Int {
        switch self {
        case .i: return 4
        case .o: return 2
        default: return 3
        }
    }

    /// Cellules (ligne, colonne) dans l'orientation de départ.
    var baseCells: [(Int, Int)] {
        switch self {
        case .i: return [(1, 0), (1, 1), (1, 2), (1, 3)]
        case .o: return [(0, 0), (0, 1), (1, 0), (1, 1)]
        case .t: return [(0, 1), (1, 0), (1, 1), (1, 2)]
        case .s: return [(0, 1), (0, 2), (1, 0), (1, 1)]
        case .z: return [(0, 0), (0, 1), (1, 1), (1, 2)]
        case .j: return [(0, 0), (1, 0), (1, 1), (1, 2)]
        case .l: return [(0, 2), (1, 0), (1, 1), (1, 2)]
        }
    }
}

struct Piece {
    var kind: TetrominoKind
    var rotation: Int = 0
    var row: Int = 0
    var col: Int = 0

    /// Cellules relatives à l'origine de la pièce, après rotation.
    var shape: [(Int, Int)] {
        let n = kind.boxSize
        var cells = kind.baseCells
        for _ in 0..<((rotation % 4 + 4) % 4) {
            cells = cells.map { (r, c) in (c, n - 1 - r) }
        }
        return cells
    }

    /// Cellules absolues sur la grille.
    var blocks: [(Int, Int)] {
        shape.map { ($0.0 + row, $0.1 + col) }
    }
}

// MARK: - Jeu

enum GameState {
    case ready, playing, paused, gameOver
}

@MainActor
final class TetrisGame: ObservableObject {
    static let columns = 10
    static let rows = 20

    @Published private(set) var board: [[TetrominoKind?]] =
        Array(repeating: Array(repeating: nil, count: TetrisGame.columns), count: TetrisGame.rows)
    @Published private(set) var current: Piece?
    @Published private(set) var next: TetrominoKind = .t
    @Published private(set) var held: TetrominoKind?
    @Published private(set) var score = 0
    @Published private(set) var lines = 0
    @Published private(set) var state: GameState = .ready
    @Published private(set) var bestScore: Int = UserDefaults.standard.integer(forKey: "bestScore")

    var level: Int { lines / 10 + 1 }

    private var bag: [TetrominoKind] = []
    private var canHold = true
    private var timer: Timer?

    private var interval: TimeInterval {
        max(0.05, 0.8 * pow(0.85, Double(level - 1)))
    }

    // MARK: Cycle de vie

    func newGame() {
        board = Array(repeating: Array(repeating: nil, count: Self.columns), count: Self.rows)
        score = 0
        lines = 0
        held = nil
        canHold = true
        bag = []
        next = drawFromBag()
        state = .playing
        spawn()
        restartTimer()
    }

    func togglePause() {
        switch state {
        case .playing:
            state = .paused
            timer?.invalidate()
        case .paused:
            state = .playing
            restartTimer()
        default:
            break
        }
    }

    private func restartTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    private func tick() {
        guard state == .playing else { return }
        if !move(rowDelta: 1, colDelta: 0) {
            lockPiece()
        }
    }

    // MARK: Génération des pièces (sac de 7)

    private func drawFromBag() -> TetrominoKind {
        if bag.isEmpty { bag = TetrominoKind.allCases.shuffled() }
        return bag.removeLast()
    }

    private func spawn() {
        let kind = next
        next = drawFromBag()
        let n = kind.boxSize
        let piece = Piece(kind: kind, rotation: 0, row: 0, col: (Self.columns - n) / 2)
        if isValid(piece) {
            current = piece
        } else {
            current = piece
            endGame()
        }
        canHold = true
    }

    private func endGame() {
        state = .gameOver
        timer?.invalidate()
        if score > bestScore {
            bestScore = score
            UserDefaults.standard.set(bestScore, forKey: "bestScore")
        }
    }

    // MARK: Collisions

    private func isValid(_ piece: Piece) -> Bool {
        for (r, c) in piece.blocks {
            if c < 0 || c >= Self.columns || r >= Self.rows { return false }
            if r >= 0 && board[r][c] != nil { return false }
        }
        return true
    }

    // MARK: Actions

    @discardableResult
    private func move(rowDelta: Int, colDelta: Int) -> Bool {
        guard var piece = current else { return false }
        piece.row += rowDelta
        piece.col += colDelta
        if isValid(piece) {
            current = piece
            return true
        }
        return false
    }

    func moveLeft() {
        guard state == .playing else { return }
        move(rowDelta: 0, colDelta: -1)
    }

    func moveRight() {
        guard state == .playing else { return }
        move(rowDelta: 0, colDelta: 1)
    }

    func softDrop() {
        guard state == .playing else { return }
        if move(rowDelta: 1, colDelta: 0) {
            score += 1
        } else {
            lockPiece()
            restartTimer()
        }
    }

    func hardDrop() {
        guard state == .playing, var piece = current else { return }
        var distance = 0
        while true {
            var test = piece
            test.row += 1
            if isValid(test) {
                piece = test
                distance += 1
            } else {
                break
            }
        }
        current = piece
        score += 2 * distance
        lockPiece()
        restartTimer()
    }

    func rotate(clockwise: Bool = true) {
        guard state == .playing, var piece = current else { return }
        piece.rotation += clockwise ? 1 : -1
        // Petits décalages ("wall kicks") si la rotation est bloquée.
        let kicks: [(Int, Int)] = [(0, 0), (0, -1), (0, 1), (0, -2), (0, 2), (-1, 0)]
        for (dr, dc) in kicks {
            var test = piece
            test.row += dr
            test.col += dc
            if isValid(test) {
                current = test
                return
            }
        }
    }

    func hold() {
        guard state == .playing, canHold, let piece = current else { return }
        let previous = held
        held = piece.kind
        if let previous {
            let n = previous.boxSize
            current = Piece(kind: previous, rotation: 0, row: 0, col: (Self.columns - n) / 2)
        } else {
            spawn()
        }
        canHold = false
    }

    // MARK: Verrouillage et lignes

    private func lockPiece() {
        guard let piece = current else { return }
        for (r, c) in piece.blocks where r >= 0 && r < Self.rows {
            board[r][c] = piece.kind
        }
        clearLines()
        spawn()
    }

    private func clearLines() {
        let remaining = board.filter { row in row.contains(where: { $0 == nil }) }
        let cleared = Self.rows - remaining.count
        guard cleared > 0 else { return }
        let empty = Array(repeating: [TetrominoKind?](repeating: nil, count: Self.columns), count: cleared)
        board = empty + remaining
        let points = [0, 100, 300, 500, 800]
        score += points[min(cleared, 4)] * level
        let oldLevel = level
        lines += cleared
        LineClearSoundPlayer.shared.play(lines: cleared)
        if level != oldLevel { restartTimer() }
    }

    // MARK: Pièce fantôme

    var ghost: Piece? {
        guard var piece = current else { return nil }
        while true {
            var test = piece
            test.row += 1
            if isValid(test) { piece = test } else { break }
        }
        return piece
    }
}

import Foundation

public struct ModeStatistics: Codable, Equatable, Sendable {
    public private(set) var solved = 0
    public private(set) var atOrBelowPar = 0
    public private(set) var hintFree = 0
    public private(set) var highScore = 0

    public var atOrBelowParPercentage: Int? {
        solved == 0 ? nil : Int((Double(atOrBelowPar) / Double(solved) * 100).rounded())
    }

    mutating func record(score: Int, swings: Int, par: Int, hints: Int) {
        solved += 1
        if swings <= par { atOrBelowPar += 1 }
        if hints == 0 { hintFree += 1 }
        highScore = max(highScore, score)
    }

    var isValid: Bool {
        (0...1_000_000_000).contains(solved) && (0...solved).contains(atOrBelowPar)
            && (0...solved).contains(hintFree) && (0...1_000_000).contains(highScore)
    }
}

public struct GameStatistics: Codable, Equatable, Sendable {
    public internal(set) var normal = ModeStatistics()
    public internal(set) var advanced = ModeStatistics()
    // The old combined record cannot reliably be assigned to either mode.
    public internal(set) var earlierOverallBest = 0

    var isValid: Bool {
        normal.isValid && advanced.isValid && (0...1_000_000).contains(earlierOverallBest)
    }
}

struct SavedPuzzle: Codable {
    var id: UUID
    var advancedMode: Bool
    var difficulty: DifficultyLevel
    var phase: GameModel.Phase
    var chain: [String]
    var parPath: [String]
    var hintSlots: [String?]
    var input: String
}

/// One write stores the finished game and its statistics together, avoiding
/// double counting (or missing a win) when the app is relaunched.
struct ProgressArchive: Codable {
    var version = 1
    var statistics: GameStatistics
    var puzzle: SavedPuzzle?
}

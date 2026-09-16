import Foundation
import Testing
@testable import WordGolfCore

private struct SeededRandom: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state
    }
}

private let basic = WordGraph.load(from: WordListResources.basicNeighborsURL)!
private let advanced = WordGraph.load(from: WordListResources.advancedNeighborsURL)!

private func lineGraph(_ words: [String]) -> WordGraph {
    var map = Dictionary(uniqueKeysWithValues: words.map { ($0, [String]()) })
    for (a, b) in zip(words, words.dropFirst()) {
        map[a]!.append(b)
        map[b]!.append(a)
    }
    return WordGraph(neighbors: map)!
}

@MainActor private func fixture() -> GameModel {
    // Only the endpoints can form a puzzle with at least two intermediate words.
    let graph = lineGraph(["head", "heal", "teal", "tell"])
    return GameModel(storage: nil, basicGraph: graph, advancedGraph: graph)
}

@MainActor private func win(_ game: GameModel) {
    for word in game.optimalPath.dropFirst().dropLast() { game.submitWord(word) }
}

@Test @MainActor func finishedGamesRejectMutation() {
    let game = fixture()
    win(game)
    #expect(game.phase == .won)
    let chain = game.wordChain
    let path = game.optimalPath
    let score = game.lastScore
    game.undo()
    game.flipDirection()
    game.giveUp()
    game.submitWord("head")
    game.getHint()
    game.typeLetters("abcd")
    #expect(game.phase == .won)
    #expect(game.wordChain == chain && game.optimalPath == path)
    #expect(game.lastScore == score && game.highScore == score)
    #expect(game.hints.isEmpty && game.currentInput.isEmpty)
    #expect(!game.canFlip && !game.canUndo && !game.canGetHint)
}

@Test @MainActor func surrenderedGamesRejectMutation() {
    let game = fixture()
    game.giveUp()
    let chain = game.wordChain
    win(game)
    game.undo()
    game.flipDirection()
    #expect(game.phase == .surrendered)
    #expect(game.wordChain == chain && game.lastScore == 0 && game.highScore == 0)
}

@Test @MainActor func undoAndFlipClearDraftAndPreserveRoute() {
    let game = fixture()
    let path = game.optimalPath
    game.getHint(slot: 1)
    let hints = game.hints
    game.currentInput = "he"
    game.flipDirection()
    #expect(game.optimalPath == Array(path.reversed()))
    #expect(game.hints == hints && game.currentInput.isEmpty)
    game.submitWord(game.optimalPath[1])
    game.currentInput = "te"
    game.undo()
    #expect(game.currentInput.isEmpty && game.wordChain.count == 2)
}

@Test @MainActor func hintSlotsAndResets() {
    let game = fixture()
    #expect(game.getHint(slot: 1) != nil)
    #expect(game.hintSlots[0] == nil && game.hintSlots[1] != nil)
    #expect(game.getHint(slot: 1) == nil)
    #expect(game.getHint(slot: 2) == nil)
    #expect(game.getHint(slot: 0, kind: .routeWord) != nil)
    #expect(Set(game.hints).count == 2 && game.hintsUsed == 2)
    #expect(!game.canGetHint && game.getHint() == nil)
    let id = game.puzzleID
    game.setDifficulty(.three)
    #expect(game.puzzleID != id && game.hints.isEmpty && game.hintsUsed == 0)
    game.getHint()
    game.setAdvancedMode(true)
    #expect(game.hints.isEmpty && game.phase == .playing)
}

@Test @MainActor func revealedRemainingHintIsNotAvailableAgain() {
    let game = fixture()
    game.getHint()
    // Orient the same four-word route so the revealed word is the last intermediate.
    if game.hints.first == game.optimalPath[1] { game.flipDirection() }
    game.submitWord(game.optimalPath[1])
    #expect(game.canPlay && !game.canGetHint)
    #expect(game.getHint(slot: 1) == nil)
    #expect(game.hintsUsed == 1)
}

@Test func scoringBoundaries() {
    #expect(GameModel.score(par: 4, swings: 4, advanced: false, hints: 0) == 4)
    #expect(GameModel.score(par: 4, swings: 3, advanced: false, hints: 0) == 5)
    #expect(GameModel.score(par: 4, swings: 6, advanced: false, hints: 1) == 1)
    #expect(GameModel.score(par: 4, swings: 20, advanced: false, hints: 2) == 1)
    #expect(GameModel.score(par: 4, swings: 20, advanced: true, hints: 2) == 6)
}

@Test @MainActor func hintPenaltyDoesNotChangeParDescription() {
    let game = fixture()
    game.getHint()
    win(game)
    #expect(game.lastScore == game.par - 1)
    #expect(game.scoreDescription == "Par")
    #expect(game.congratulationsMessage == "Par! Well done!")
}

@Test func fullSearchAndExplicitBounds() {
    #expect(basic.shortestPath(from: "aces", to: "neon")?.count == 14)
    #expect(basic.shortestPath(from: "aces", to: "neon", maxDepth: 10) == nil)
    #expect(advanced.shortestPath(from: "abba", to: "jizz")?.count == 12)
    #expect(basic.shortestPath(from: "head", to: "head") == ["head"])
    #expect(basic.shortestPath(from: "xxxx", to: "xxxx") == nil)
    #expect(basic.shortestPath(from: "head", to: "tail", isCancelled: { true }) == nil)
    let disconnected = WordGraph(neighbors: ["head": [], "tail": []])!
    #expect(disconnected.shortestPath(from: "head", to: "tail") == nil)
}

@Test func generatedPuzzlesRespectEveryDifficulty() {
    var random = SeededRandom(state: 42)
    for graph in [basic, advanced] {
        for level in DifficultyLevel.allCases {
            for _ in 0..<40 {
                let maxSwings = level == .unlimited ? Int.max : level.rawValue
                let path = graph.puzzle(minSwings: 2, maxSwings: maxSwings, using: &random)!
                #expect(path.count - 2 >= 2 && path.count - 2 <= maxSwings)
                for (a, b) in zip(path, path.dropFirst()) {
                    #expect(graph.neighbors[a]!.contains(b))
                }
                #expect(graph.shortestPath(from: path.first!, to: path.last!)!.count == path.count)
            }
        }
    }
}

@Test func generationNeverRelaxesConstraints() {
    var random = SeededRandom(state: 1)
    let small = lineGraph(["head", "heal", "teal"])
    #expect(small.puzzle(minSwings: 2, maxSwings: 2, using: &random) == nil)
    #expect(basic.puzzle(minSwings: 12, maxSwings: 12, using: &random)?.count == 14)
    #expect(basic.puzzle(minSwings: 12, maxSwings: .max, using: &random)!.count >= 14)
}

@Test @MainActor func unavailableResourcesDisablePlay() {
    let game = GameModel(storage: nil, basicGraph: nil, advancedGraph: advanced)
    #expect(!game.dictionariesLoaded && game.phase == .unavailable)
    #expect(!game.statusMessage.isEmpty)
    game.submitWord("head")
    game.giveUp()
    #expect(game.phase == .unavailable && game.wordChain.isEmpty)
    let incomplete = GameModel(storage: nil, basicGraph: basic,
                               advancedGraph: lineGraph(["head", "heal"]))
    #expect(!incomplete.dictionariesLoaded && !incomplete.canPlay)
    let small = lineGraph(["head", "heal"])
    let impossible = GameModel(storage: nil, basicGraph: small, advancedGraph: small)
    #expect(impossible.phase == .unavailable && !impossible.statusMessage.isEmpty)
}

@Test func graphsRejectCorruptionAndContainAllNeighbors() {
    #expect(WordGraph(neighbors: [:]) == nil)
    #expect(WordGraph(neighbors: ["head": ["tail"], "tail": ["head"]]) == nil)
    #expect(WordGraph(neighbors: ["head": ["heal"], "heal": []]) == nil)
    #expect(WordGraph(neighbors: ["HEAD": []]) == nil)
    #expect(basic.words.isSubset(of: advanced.words))
    for graph in [basic, advanced] {
        for word in graph.words {
            var expected = Set<String>()
            let chars = Array(word)
            for index in chars.indices {
                for letter in "abcdefghijklmnopqrstuvwxyz" where letter != chars[index] {
                    var candidate = chars
                    candidate[index] = letter
                    let next = String(candidate)
                    if graph.words.contains(next) { expected.insert(next) }
                }
            }
            #expect(Set(graph.neighbors[word]!) == expected)
        }
    }
}

@Test func documentedPathsArePlayableAndScoredCorrectly() {
    let normal = ["head", "held", "hell", "tell", "tall", "tail"]
    let shortcut = ["head", "tead", "teal", "teil", "tail"]
    for (graph, path) in [(basic, normal), (advanced, shortcut)] {
        for (a, b) in zip(path, path.dropFirst()) { #expect(graph.neighbors[a]!.contains(b)) }
        #expect(graph.shortestPath(from: path.first!, to: path.last!)!.count == path.count)
    }
    #expect(GameModel.score(par: normal.count - 2, swings: shortcut.count - 2, advanced: false, hints: 0) == 5)
}

@Test @MainActor func solverCancellationAndReplacement() async throws {
    let game = fixture()
    for start in ["xxxx", "head"] {
        game.findPathForSolver(from: start, to: start, useAdvanced: false)
        game.resetSolver()
        try await Task.sleep(for: .milliseconds(30))
        #expect(game.solverFoundPath == nil && game.solverErrorMessage == nil && !game.solverIsSearching)
    }
    game.findPathForSolver(from: "xxxx", to: "head", useAdvanced: false)
    game.findPathForSolver(from: "head", to: "tell", useAdvanced: false)
    try await waitForSolver(game)
    #expect(game.solverFoundPath == ["head", "heal", "teal", "tell"])
    #expect(game.solverErrorMessage == nil)
}

@MainActor private func waitForSolver(_ game: GameModel) async throws {
    for _ in 0..<200 {
        if !game.solverIsSearching { return }
        try await Task.sleep(for: .milliseconds(5))
    }
    Issue.record("Solver did not complete")
}

@Test @MainActor func solverLifecycleAndLongPath() async throws {
    let game = GameModel(storage: nil)
    game.findPathForSolver(from: "aces", to: "neon", useAdvanced: false)
    try await waitForSolver(game)
    #expect(game.solverFoundPath?.count == 14 && game.gaveUp)
    game.newChallenge()
    #expect(game.solverFoundPath == nil && game.canPlay)
    game.findPathForSolver(from: game.currentWord, to: game.targetWord, useAdvanced: false)
    #expect(game.gaveUp) // Even if the same solver window remains open.
    try await waitForSolver(game)
    game.newChallenge()
    win(game)
    let score = game.lastScore
    game.findPathForSolver(from: "head", to: "head", useAdvanced: false)
    try await waitForSolver(game)
    #expect(game.phase == .won && game.lastScore == score)
    #expect(game.solverFoundPath == ["head"])
}

@Test @MainActor func hardwareInputUsesSmartKeyboardRules() {
    let game = fixture()
    let source = game.sourceWordForInput
    game.typeLetters(source.uppercased())
    #expect(game.currentInput == source)
    game.typeLetters("abc123")
    #expect(game.currentInput == source)
    game.deleteInputCharacter()
    #expect(game.currentInput == String(source.dropLast()))
    game.currentInput = ""
    let replacement: Character = source.first == "a" ? "b" : "a"
    game.typeLetters(String(replacement))
    game.typeLetters(String(source.dropFirst()))
    #expect(game.currentInput == String(replacement) + source.dropFirst())
}

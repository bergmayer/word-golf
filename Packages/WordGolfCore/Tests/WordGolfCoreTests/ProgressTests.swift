import Foundation
import Testing
@testable import WordGolfCore

private final class MemoryProgressStorage: GameSettingsStorage {
    var difficulty: DifficultyLevel? = .four
    var advanced = false
    var highScore = 0
    var progress: Data?
    func loadDifficulty() -> DifficultyLevel? { difficulty }
    func saveDifficulty(_ level: DifficultyLevel) { difficulty = level }
    func loadAdvancedMode() -> Bool { advanced }
    func saveAdvancedMode(_ enabled: Bool) { advanced = enabled }
    func loadHighScore() -> Int { highScore }
    func saveHighScore(_ score: Int) { highScore = score }
    func loadProgress() -> Data? { progress }
    func saveProgress(_ data: Data) { progress = data }
}

private let testGraph: WordGraph = {
    let words = ["head", "heal", "teal", "tell", "tall", "tail"]
    var map = Dictionary(uniqueKeysWithValues: words.map { ($0, [String]()) })
    for (a, b) in zip(words, words.dropFirst()) { map[a]!.append(b); map[b]!.append(a) }
    return WordGraph(neighbors: map)!
}()

@MainActor private func progressGame(_ storage: MemoryProgressStorage) -> GameModel {
    GameModel(storage: storage, basicGraph: testGraph, advancedGraph: testGraph,
              normalEndpoints: ["head", "tail"])
}

@MainActor private func solve(_ game: GameModel) {
    for word in game.optimalPath.dropFirst().dropLast() { game.submitWord(word) }
}

@Test @MainActor func savesAndRestoresMovesHintsAndDraft() throws {
    let storage = MemoryProgressStorage()
    let game = progressGame(storage)
    let hint = try #require(game.getHint(slot: 1))
    game.submitWord(hint)
    game.currentInput = String(game.sourceWordForInput.prefix(2))
    let restored = progressGame(storage)
    #expect(restored.puzzleID == game.puzzleID)
    #expect(restored.wordChain == game.wordChain && restored.optimalPath == game.optimalPath)
    #expect(restored.hintSlots == game.hintSlots && restored.currentInput == game.currentInput)
    #expect(restored.phase == .playing && restored.statistics.normal.solved == 0)
    restored.undo()
    let afterUndo = progressGame(storage)
    #expect(afterUndo.wordChain.count == 2 && afterUndo.currentInput.isEmpty)
    afterUndo.flipDirection()
    #expect(progressGame(storage).wordChain == afterUndo.wordChain)
}

@Test @MainActor func completedGameAndStatisticsAreRestoredExactlyOnce() {
    let storage = MemoryProgressStorage()
    let game = progressGame(storage)
    solve(game)
    #expect(game.statistics.normal.solved == 1)
    #expect(game.statistics.normal.hintFree == 1 && game.statistics.normal.atOrBelowParPercentage == 100)
    let score = game.lastScore
    for _ in 0..<3 {
        let restored = progressGame(storage)
        #expect(restored.phase == .won && restored.lastScore == score)
        #expect(restored.shortestSolution == game.shortestSolution)
        restored.giveUp()
        solve(restored)
        #expect(restored.statistics.normal.solved == 1)
    }
}

@Test @MainActor func newGamesAndModesKeepSeparateStatistics() {
    let storage = MemoryProgressStorage()
    storage.highScore = 15
    let game = progressGame(storage)
    #expect(game.statistics.earlierOverallBest == 15)
    solve(game)
    game.setAdvancedMode(true)
    game.getHint()
    solve(game)
    #expect(game.statistics.normal.solved == 1 && game.statistics.advanced.solved == 1)
    #expect(game.statistics.normal.hintFree == 1 && game.statistics.advanced.hintFree == 0)
    #expect(game.modeStatistics == game.statistics.advanced)
    let restored = progressGame(storage)
    #expect(restored.statistics == game.statistics && restored.advancedMode)
    restored.newChallenge()
    #expect(restored.phase == .playing && restored.hintsUsed == 0)
    let id = restored.puzzleID
    #expect(progressGame(storage).puzzleID == id)
    restored.giveUp()
    #expect(progressGame(storage).phase == .surrendered)
    #expect(progressGame(storage).statistics.advanced.solved == 1)
}

@Test @MainActor func malformedSaveDoesNotBreakGameOrDiscardValidStatistics() throws {
    let storage = MemoryProgressStorage()
    storage.progress = Data("not json".utf8)
    let game = progressGame(storage)
    #expect(game.canPlay)
    solve(game)
    var archive = try JSONDecoder().decode(ProgressArchive.self, from: #require(storage.progress))
    archive.puzzle?.chain = ["head", "tail"]
    archive.puzzle?.phase = .won // An invalid claimed winning chain.
    storage.progress = try JSONEncoder().encode(archive)
    let restored = progressGame(storage)
    #expect(restored.canPlay && restored.puzzleID != game.puzzleID)
    #expect(restored.statistics.normal.solved == 1)
}

@Test @MainActor func restoresOlderEndpointsWithoutApplyingNewCuration() {
    let storage = MemoryProgressStorage()
    let game = progressGame(storage)
    let restored = GameModel(storage: storage, basicGraph: testGraph, advancedGraph: testGraph,
                             normalEndpoints: ["heal", "tall"])
    #expect(restored.puzzleID == game.puzzleID && restored.wordChain == game.wordChain)
    restored.newChallenge()
    #expect(Set([restored.currentWord, restored.targetWord]) == ["heal", "tall"])
}

@Test @MainActor func nextStepHintsAreLegalAndRepeatedRequestsDoNotCharge() throws {
    let game = progressGame(MemoryProgressStorage())
    let hint = try #require(game.getHint())
    #expect(game.isValidTransformation(from: game.sourceWordForInput, to: hint))
    #expect(game.getHint() == nil && game.hintsUsed == 1)
    game.submitWord(hint)
    let second = try #require(game.getHint())
    #expect(second != hint && game.isValidTransformation(from: game.sourceWordForInput, to: second))
    #expect(game.hintsUsed == 2)
}

@Test @MainActor func deadEndHintRecommendsUndoWithoutCharging() throws {
    let storage = MemoryProgressStorage()
    var neighbors = testGraph.neighbors
    neighbors["heal"]!.append("heap")
    neighbors["heap"] = ["heal"]
    let graph = WordGraph(neighbors: neighbors)!
    let game = GameModel(storage: storage, basicGraph: graph, advancedGraph: graph,
                         normalEndpoints: ["head", "tail"])
    if game.currentWord != "head" { game.flipDirection() }
    game.submitWord("heal")
    game.submitWord("heap")
    #expect(game.canGetHint)
    #expect(game.getHint() == nil && game.hintsUsed == 0)
    #expect(game.statusMessage.contains("Undo"))
    game.undo()
    #expect(game.getHint() == "teal")
}

@Test @MainActor func shortestResultUsesAllAcceptedWords() throws {
    let storage = MemoryProgressStorage()
    let game = GameModel(storage: storage)
    solve(game)
    let advanced = WordGraph.load(from: WordListResources.advancedNeighborsURL)!
    let expected = advanced.shortestPath(from: game.currentWord, to: game.targetWord)
    #expect(game.shortestSolution == expected)
    #expect(game.shortestSolution.count <= game.optimalPath.count)
    #expect(game.scoreBeforeHints - game.actualHintDeduction == game.lastScore)
}

@Test func statisticsPercentageAndHintFloor() {
    var stats = ModeStatistics()
    #expect(stats.atOrBelowParPercentage == nil)
    stats.record(score: 4, swings: 4, par: 4, hints: 0)
    stats.record(score: 1, swings: 8, par: 4, hints: 2)
    #expect(stats.solved == 2 && stats.atOrBelowParPercentage == 50)
    #expect(stats.hintFree == 1 && stats.highScore == 4)
}

@Test @MainActor func userDefaultsProgressRoundTrip() {
    let suite = "WordGolfTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    let storage = UserDefaultsStorage(defaults: defaults)
    let game = GameModel(storage: storage, basicGraph: testGraph, advancedGraph: testGraph,
                         normalEndpoints: ["head", "tail"])
    game.currentInput = "HE!"
    let restored = GameModel(storage: UserDefaultsStorage(defaults: defaults), basicGraph: testGraph,
                             advancedGraph: testGraph)
    #expect(restored.puzzleID == game.puzzleID && restored.currentInput == "he")
}

@Test @MainActor func normalGenerationUsesCuratedEndpointsOnly() {
    let game = GameModel(storage: nil)
    let basic = WordGraph.load(from: WordListResources.basicNeighborsURL)!
    // The resource URL is next to the publicly available bundled graph URL.
    let url = WordListResources.basicNeighborsURL!.deletingLastPathComponent()
        .appendingPathComponent("endpoints_normal.txt")
    let endpoints = Set(try! String(contentsOf: url, encoding: .utf8).split(separator: "\n").map(String.init))
    #expect(endpoints.isSubset(of: basic.words))
    #expect(!endpoints.contains("ares") && !endpoints.contains("tres") && !endpoints.contains("john"))
    #expect(endpoints.contains("head") && endpoints.contains("tail"))
    for level in DifficultyLevel.allCases {
        game.setDifficulty(level)
        for _ in 0..<20 {
            game.newChallenge()
            #expect(endpoints.contains(game.currentWord) && endpoints.contains(game.targetWord))
            #expect(game.par >= 2 && game.par <= level.rawValue)
        }
    }
}

@Test @MainActor func resourceFailureDoesNotOverwriteSavedProgress() {
    let storage = MemoryProgressStorage()
    let game = progressGame(storage)
    game.currentInput = "he"
    let before = storage.progress
    let broken = GameModel(storage: storage, basicGraph: nil, advancedGraph: testGraph)
    #expect(!broken.canPlay && storage.progress == before)
    #expect(progressGame(storage).puzzleID == game.puzzleID)
}

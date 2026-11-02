//
//  GameModel.swift
//  WordGolfCore
//
//  Game logic and state management for Word Golf
//

import Foundation
import Combine

/// Helper to access word list resources from the package bundle
public enum WordListResources {
    /// Get the URL for the precomputed basic neighbors map (binary plist)
    public static var basicNeighborsURL: URL? {
        Bundle.module.url(forResource: "neighbors_basic", withExtension: "plist")
    }

    /// Get the URL for the precomputed advanced neighbors map (binary plist)
    public static var advancedNeighborsURL: URL? {
        Bundle.module.url(forResource: "neighbors_advanced", withExtension: "plist")
    }

    /// Load precomputed neighbors map from binary plist (very fast)
    public static func loadNeighbors(from url: URL) -> [String: [String]] {
        do {
            let data = try Data(contentsOf: url)
            if let map = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: [String]] {
                return map
            }
        } catch {
            print("Error loading neighbors from \(url): \(error)")
        }
        return [:]
    }
}

/// Protocol for persisting game settings
public protocol GameSettingsStorage {
    func loadDifficulty() -> DifficultyLevel?
    func saveDifficulty(_ level: DifficultyLevel)
    func loadAdvancedMode() -> Bool
    func saveAdvancedMode(_ enabled: Bool)
    func loadHighScore() -> Int
    func saveHighScore(_ score: Int)
    func loadProgress() -> Data?
    func saveProgress(_ data: Data)
}

public extension GameSettingsStorage {
    func loadProgress() -> Data? { nil }
    func saveProgress(_ data: Data) {}
}

/// Default storage using UserDefaults
public class UserDefaultsStorage: GameSettingsStorage {
    private static let difficultyKey = "WordGolf.difficulty"
    private static let advancedModeKey = "WordGolf.advancedMode"
    private static let highScoreKey = "WordGolf.highScore"

    private let defaults: UserDefaults
    public init(defaults: UserDefaults = .standard) { self.defaults = defaults }
    public func loadProgress() -> Data? { defaults.data(forKey: "WordGolf.progress.v1") }
    public func saveProgress(_ data: Data) { defaults.set(data, forKey: "WordGolf.progress.v1") }

    public func loadDifficulty() -> DifficultyLevel? {
        let savedValue = defaults.integer(forKey: Self.difficultyKey)
        if savedValue > 0 {
            return DifficultyLevel(rawValue: savedValue)
        }
        return nil
    }

    public func saveDifficulty(_ level: DifficultyLevel) {
        defaults.set(level.rawValue, forKey: Self.difficultyKey)
    }

    public func loadAdvancedMode() -> Bool {
        return defaults.bool(forKey: Self.advancedModeKey)
    }

    public func saveAdvancedMode(_ enabled: Bool) {
        defaults.set(enabled, forKey: Self.advancedModeKey)
    }

    public func loadHighScore() -> Int {
        return defaults.integer(forKey: Self.highScoreKey)
    }

    public func saveHighScore(_ score: Int) {
        defaults.set(score, forKey: Self.highScoreKey)
    }
}

@MainActor
public class GameModel: ObservableObject {
    // MARK: - Constants
    private enum Constants {
        static let maxHints = 2
        static let minGuessCount = 2
    }

    // MARK: - Published Properties
    @Published public private(set) var wordChain: [String] = []
    @Published public private(set) var currentWord: String = ""
    @Published public private(set) var targetWord: String = ""
    public enum Phase: String, Equatable, Codable, Sendable {
        case unavailable, playing, won, surrendered
    }
    @Published public private(set) var phase: Phase = .unavailable
    @Published public private(set) var puzzleID = UUID()
    public var gameWon: Bool { phase == .won || phase == .surrendered }
    public var gaveUp: Bool { phase == .surrendered }
    public var canPlay: Bool { phase == .playing }
    @Published public private(set) var statusMessage: String = ""
    @Published public private(set) var hintSlots: [String?] = [nil, nil]
    public var hints: [String] { hintSlots.compactMap { $0 } }
    public var hintsUsed: Int { hints.count }
    @Published public var currentInput: String = "" {
        didSet { persistProgress() }
    }
    @Published public private(set) var statistics = GameStatistics()
    @Published public private(set) var shortestSolution: [String] = []
    public var modeStatistics: ModeStatistics { advancedMode ? statistics.advanced : statistics.normal }
    public var modeName: String { advancedMode ? "Advanced" : "Normal" }
    public var scoreBeforeHints: Int { Self.score(par: par, swings: userSwings, advanced: advancedMode, hints: 0) }
    public var actualHintDeduction: Int { max(0, scoreBeforeHints - lastScore) }
    @Published public private(set) var dictionariesLoaded: Bool = false
    @Published public private(set) var difficulty: DifficultyLevel {
        didSet {
            storage?.saveDifficulty(difficulty)
        }
    }
    @Published public private(set) var advancedMode: Bool {
        didSet {
            storage?.saveAdvancedMode(advancedMode)
        }
    }
    @Published public private(set) var highScore: Int {
        didSet {
            storage?.saveHighScore(highScore)
        }
    }
    @Published public private(set) var lastScore: Int = 0

    // MARK: - Solver Properties
    public enum SolverState: Equatable {
        case idle
        case searching(UUID)
        case found([String])
        case failed(String)
    }
    @Published public private(set) var solverState: SolverState = .idle
    public var solverFoundPath: [String]? {
        if case .found(let path) = solverState { return path }; return nil
    }
    public var solverErrorMessage: String? {
        if case .failed(let message) = solverState { return message }; return nil
    }
    public var solverIsSearching: Bool {
        if case .searching = solverState { return true }; return false
    }
    private var solverSearchTask: Task<Void, Never>?

    private let basicGraph: WordGraph?
    private let advancedGraph: WordGraph?
    private(set) public var optimalPath: [String] = []
    private let storage: GameSettingsStorage?
    private let normalEndpoints: Set<String>
    private var persistenceEnabled = false
    private var mutationDepth = 0
    private var hintRouteCache: (chain: [String], path: [String]?)?

    private static let bundledEndpoints: Set<String> = {
        guard let url = Bundle.module.url(forResource: "endpoints_normal", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return Set(text.split(whereSeparator: { $0.isWhitespace }).map(String.init))
    }()

    private static let bundledBasicGraph = WordGraph.load(from: WordListResources.basicNeighborsURL)
    private static let bundledAdvancedGraph = WordGraph.load(from: WordListResources.advancedNeighborsURL)

    public convenience init(storage: GameSettingsStorage? = UserDefaultsStorage()) {
        self.init(storage: storage,
                  basicGraph: Self.bundledBasicGraph,
                  advancedGraph: Self.bundledAdvancedGraph, normalEndpoints: Self.bundledEndpoints)
    }

    // Dependency injection for resource failures and deterministic graph fixtures.
    init(storage: GameSettingsStorage?, basicGraph: WordGraph?, advancedGraph: WordGraph?, normalEndpoints: Set<String>? = nil) {
        self.storage = storage
        self.basicGraph = basicGraph
        self.advancedGraph = advancedGraph
        self.normalEndpoints = normalEndpoints ?? basicGraph?.words ?? []
        self.difficulty = storage?.loadDifficulty() ?? .four
        self.advancedMode = storage?.loadAdvancedMode() ?? false
        self.highScore = storage?.loadHighScore() ?? 0
        dictionariesLoaded = basicGraph.map { $0.words.isSubset(of: advancedGraph?.words ?? []) } ?? false
        statistics.earlierOverallBest = highScore
        let archive = storage?.loadProgress().flatMap { try? JSONDecoder().decode(ProgressArchive.self, from: $0) }
        if let archive, archive.version == 1, archive.statistics.isValid {
            statistics = archive.statistics
        }
        if !dictionariesLoaded || archive?.version != 1 || archive?.puzzle.map(restorePuzzle) != true {
            generateNewPuzzle()
        }
        persistenceEnabled = true
        persistProgress()
    }

    private func beginMutation() { mutationDepth += 1 }
    private func endMutation() {
        mutationDepth -= 1
        persistProgress()
    }

    private func persistProgress() {
        guard persistenceEnabled, dictionariesLoaded, mutationDepth == 0, let storage else { return }
        let puzzle: SavedPuzzle? = phase == .unavailable ? nil : SavedPuzzle(
            id: puzzleID, advancedMode: advancedMode, difficulty: difficulty, phase: phase,
            chain: wordChain, parPath: optimalPath, hintSlots: hintSlots,
            input: String(currentInput.lowercased().filter { KeyboardLogic.allLetters.contains($0) }.prefix(4)))
        let archive = ProgressArchive(statistics: statistics, puzzle: puzzle)
        if let data = try? JSONEncoder().encode(archive) { storage.saveProgress(data) }
    }

    private func restorePuzzle(_ saved: SavedPuzzle) -> Bool {
        guard saved.phase != .unavailable, saved.chain.count >= 2,
              saved.chain.count <= validationDictionary.count,
              Set(saved.chain).count == saved.chain.count,
              saved.chain.allSatisfy(validationDictionary.contains),
              saved.hintSlots.count == Constants.maxHints,
              Set(saved.hintSlots.compactMap { $0 }).count == saved.hintSlots.compactMap({ $0 }).count,
              saved.hintSlots.compactMap({ $0 }).allSatisfy(validationDictionary.contains),
              saved.input.count <= 4,
              saved.input.utf8.allSatisfy({ (97...122).contains($0) }),
              let start = saved.chain.first, let end = saved.chain.last,
              let graph = saved.advancedMode ? advancedGraph : basicGraph,
              let recomputed = graph.shortestPath(from: start, to: end),
              saved.parPath.count == recomputed.count,
              saved.parPath.first == start, saved.parPath.last == end,
              saved.parPath.allSatisfy(graph.words.contains), isValidPath(saved.parPath) else { return false }
        let played = Array(saved.chain.dropLast())
        if played.count > 1 && !isValidPath(played) { return false }
        let connectsToHole = isValidTransformation(from: played.last!, to: end)
        if saved.phase == .won && !connectsToHole { return false }
        if saved.phase == .playing && connectsToHole { return false }
        difficulty = saved.difficulty
        advancedMode = saved.advancedMode
        puzzleID = saved.id
        currentWord = start
        targetWord = end
        wordChain = saved.chain
        optimalPath = saved.parPath
        hintSlots = saved.hintSlots
        currentInput = saved.phase == .playing ? saved.input : ""
        phase = saved.phase
        lastScore = phase == .won ? calculateScore() : 0
        if gameWon { shortestSolution = advancedGraph?.shortestPath(from: start, to: end) ?? optimalPath }
        return true
    }

    /// Validate that every consecutive pair in a path differs by exactly one letter
    private func isValidPath(_ path: [String]) -> Bool {
        guard path.count >= 2 else { return false }
        for i in 0..<(path.count - 1) {
            if !isValidTransformation(from: path[i], to: path[i + 1]) {
                print("INVALID PATH: '\(path[i])' -> '\(path[i + 1])' differs by more than one letter!")
                return false
            }
        }
        return true
    }

    /// Generate a new random puzzle (called from init and newChallenge)
    private func generateNewPuzzle() {
        beginMutation()
        defer { endMutation() }
        resetSolver()
        guard dictionariesLoaded, let graph = puzzleGraph else {
            clearPuzzle(message: "Word lists could not be loaded. Please reinstall Word Golf.")
            return
        }
        var random = SystemRandomNumberGenerator()
        let maxSwings = difficulty == .unlimited ? Int.max : difficulty.rawValue
        guard let finalPath = graph.puzzle(minSwings: Constants.minGuessCount,
                                          maxSwings: maxSwings, endpoints: advancedMode ? nil : normalEndpoints, using: &random),
              isValidPath(finalPath) else {
            clearPuzzle(message: "No puzzle is available at this difficulty. Choose another difficulty.")
            return
        }

        // Final safety check - this should never fail if isValidPath works correctly
        assert(isValidPath(finalPath), "Generated puzzle path is invalid!")

        currentWord = finalPath.first!
        targetWord = finalPath.last!
        shortestSolution = []
        hintRouteCache = nil
        optimalPath = finalPath
        wordChain = [currentWord, targetWord]
        phase = .playing
        puzzleID = UUID()
        statusMessage = ""
        hintSlots = [nil, nil]
        currentInput = ""
        lastScore = 0
    }


    private func clearPuzzle(message: String) {
        phase = .unavailable
        puzzleID = UUID()
        currentWord = ""
        targetWord = ""
        wordChain = []
        shortestSolution = []
        hintRouteCache = nil
        optimalPath = []
        hintSlots = [nil, nil]
        currentInput = ""
        lastScore = 0
        statusMessage = message
    }

    private var puzzleGraph: WordGraph? { advancedMode ? advancedGraph : basicGraph }

    public var validationDictionary: Set<String> { advancedGraph?.words ?? [] }
    public var basicWordCount: Int { basicGraph?.words.count ?? 0 }
    public var advancedWordCount: Int { advancedGraph?.words.count ?? 0 }

    // MARK: - Game Logic
    public func newChallenge() {
        generateNewPuzzle()
    }

    public func setDifficulty(_ level: DifficultyLevel) {
        beginMutation()
        defer { endMutation() }
        difficulty = level
        newChallenge()
    }

    public func setAdvancedMode(_ enabled: Bool) {
        beginMutation()
        defer { endMutation() }
        advancedMode = enabled
        newChallenge()
    }

    public func typeLetters(_ text: String) {
        guard canPlay else { return }
        for letter in text.lowercased() {
            let allowed = KeyboardLogic.allowedLetters(currentInput: currentInput, sourceWord: sourceWordForInput)
            guard allowed.contains(letter) else { continue }
            currentInput.append(letter)
        }
    }

    public func deleteInputCharacter() {
        guard canPlay, !currentInput.isEmpty else { return }
        currentInput.removeLast()
    }

    public func submitWord(_ guess: String) {
        beginMutation()
        defer { endMutation() }
        guard canPlay, wordChain.count >= 2 else { return }
        let word = guess.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)

        // Validate word exists in validation dictionary (allows advanced words in Normal mode)
        guard validationDictionary.contains(word) else {
            statusMessage = "Not a playable word!"
            currentInput = ""
            return
        }

        // Check if trying to submit target word directly
        if word == targetWord {
            if wordChain.count == 2 {
                if isValidTransformation(from: currentWord, to: targetWord) {
                    completeGame(won: true)
                    return
                } else {
                    statusMessage = "You can only change one letter at a time!"
                    currentInput = ""
                    return
                }
            } else {
                statusMessage = "That word is already in the chain."
                currentInput = ""
                return
            }
        }

        // Check if word already in chain
        if wordChain.contains(word) {
            statusMessage = "That word is already in the chain."
            currentInput = ""
            return
        }

        // Validate transformation from previous word
        let previousWord = wordChain[wordChain.count - 2]
        guard isValidTransformation(from: previousWord, to: word) else {
            statusMessage = "You can only change one letter at a time!"
            currentInput = ""
            return
        }

        // Insert word before target
        wordChain.insert(word, at: wordChain.count - 1)

        // Check if we've reached the target
        if isValidTransformation(from: word, to: targetWord) {
            completeGame(won: true)
        } else {
            statusMessage = ""
        }

        currentInput = ""
    }

    private func completeGame(won: Bool) {
        guard canPlay else { return }
        phase = won ? .won : .surrendered
        currentInput = ""
        statusMessage = ""

        shortestSolution = advancedGraph?.shortestPath(from: currentWord, to: targetWord) ?? optimalPath
        if won {
            lastScore = calculateScore()
            if advancedMode {
                statistics.advanced.record(score: lastScore, swings: userSwings, par: par, hints: hintsUsed)
            } else {
                statistics.normal.record(score: lastScore, swings: userSwings, par: par, hints: hintsUsed)
            }
            if lastScore > highScore {
                highScore = lastScore
            }
        }
    }

    public func undo() {
        beginMutation()
        defer { endMutation() }
        guard canUndo else { return }
        wordChain.remove(at: wordChain.count - 2)
        currentInput = ""
        statusMessage = ""
    }

    public func flipDirection() {
        beginMutation()
        defer { endMutation() }
        guard canFlip else { return }
        swap(&currentWord, &targetWord)
        // Preserve the same route (and the relevance of any revealed hints).
        optimalPath.reverse()
        wordChain = [currentWord, targetWord]
        currentInput = ""
        statusMessage = ""
    }

    private var availableHintWords: [String] {
        optimalPath.dropFirst().dropLast().filter { !wordChain.contains($0) && !hints.contains($0) }
    }

    public enum HintKind { case nextStep, routeWord }

    private var nextHintWord: String? {
        if hintRouteCache?.chain != wordChain {
            // Earlier words cannot be played again. Find a route that remains legal.
            let excluded = Set(wordChain.dropLast().dropLast())
            let path = advancedGraph?.shortestPath(from: sourceWordForInput, to: targetWord, excluding: excluded)
            hintRouteCache = (wordChain, path)
        }
        return hintRouteCache?.path?.dropFirst().first
    }

    public var canGetRouteHint: Bool {
        canPlay && hintsUsed < Constants.maxHints && !availableHintWords.isEmpty
    }

    @discardableResult
    public func getHint(slot requestedSlot: Int? = nil, kind: HintKind = .nextStep) -> String? {
        beginMutation()
        defer { endMutation() }
        guard canPlay, hintsUsed < Constants.maxHints,
              let slot = requestedSlot ?? hintSlots.firstIndex(of: nil),
              hintSlots.indices.contains(slot), hintSlots[slot] == nil else { return nil }
        let candidate = kind == .nextStep ? nextHintWord : availableHintWords.randomElement()
        guard let word = candidate, !hints.contains(word) else {
            if kind == .nextStep {
                statusMessage = candidate == nil
                    ? "No unused route from here. Undo a move, then try a hint again."
                    : "Play the revealed next step before asking for another hint."
            }
            return nil
        }
        hintSlots[slot] = word
        statusMessage = ""
        return word
    }

    public func giveUp() {
        beginMutation()
        defer { endMutation() }
        guard canPlay else { return }
        completeGame(won: false)
        lastScore = 0
    }

    // MARK: - Solver Logic
    public func findPathForSolver(from start: String, to end: String, useAdvanced: Bool) {
        // Enforce this rule for every puzzle, regardless of solver-window lifetime.
        giveUp()
        resetSolver()
        let requestID = UUID()
        solverState = .searching(requestID)
        let graph = useAdvanced ? advancedGraph : basicGraph
        let dictionaryName = useAdvanced ? "advanced" : "basic"
        let start = start.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        let end = end.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)

        solverSearchTask = Task.detached(priority: .userInitiated) { [weak self] in
            let path: [String]?
            let error: String?
            if let graph {
                if !graph.words.contains(start) {
                    path = nil
                    error = "'\(start)' is not in the \(dictionaryName) dictionary."
                } else if !graph.words.contains(end) {
                    path = nil
                    error = "'\(end)' is not in the \(dictionaryName) dictionary."
                } else {
                    path = graph.shortestPath(from: start, to: end, isCancelled: { Task.isCancelled })
                    error = path == nil ? "No path exists between '\(start)' and '\(end)'." : nil
                }
            } else {
                path = nil
                error = "The \(dictionaryName) word list could not be loaded. Please reinstall Word Golf."
            }
            guard !Task.isCancelled else { return }
            await self?.finishSolver(requestID: requestID, path: path, error: error)
        }
    }

    public func resetSolver() {
        solverState = .idle
        solverSearchTask?.cancel()
        solverSearchTask = nil
    }

    private func finishSolver(requestID: UUID, path: [String]?, error: String?) {
        // Check identity on the actor that owns state, after the suspension point.
        guard solverState == .searching(requestID) else { return }
        if let path { solverState = .found(path) }
        else { solverState = .failed(error ?? "No path found.") }
        solverSearchTask = nil
    }

    // MARK: - Scoring System

    /// Calculate score based on swings (words played between tee and hole)
    ///
    /// Normal Mode:
    /// - At par: Score = Par
    /// - Under par: Score = Par + (Par - UserSwings) bonus
    /// - Over par: Score = max(1, Par - (UserSwings - Par))
    ///
    /// Advanced Mode:
    /// - Always: Score = 2 * Par (no penalties, no bonuses possible)
    ///
    /// Hint penalty: Lose 1 point for each hint used (minimum score: 1)
    public func calculateScore() -> Int {
        Self.score(par: par, swings: userSwings, advanced: advancedMode, hints: hintsUsed)
    }

    nonisolated static func score(par: Int, swings: Int, advanced: Bool, hints: Int) -> Int {
        let base = advanced ? par * 2 : max(1, 2 * par - swings)
        return max(1, base - hints)
    }

    /// Par is the number of swings (words played between tee and hole)
    public var par: Int {
        return max(0, optimalPath.count - 2)
    }

    /// User's chain length (including start and end)
    public var userChainLength: Int {
        return wordChain.count
    }

    /// User's number of swings (words played between tee and hole)
    public var userSwings: Int {
        return max(0, wordChain.count - 2)
    }

    /// Score description for display (comparing swings to par)
    public var scoreDescription: String {
        let par = self.par
        let swings = userSwings
        let diff = par - swings

        if diff > 2 {
            return "Albatross!"
        } else if diff == 2 {
            return "Eagle!"
        } else if diff == 1 {
            return "Birdie!"
        } else if diff == 0 {
            return "Par"
        } else if diff == -1 {
            return "Bogey"
        } else if diff == -2 {
            return "Double Bogey"
        } else {
            return "+\(-diff)"
        }
    }

    public var congratulationsMessage: String {
        switch par - userSwings {
        case 3...: return "Albatross! Incredible!"
        case 2: return "Eagle! Amazing!"
        case 1: return "Birdie! Nice work!"
        case 0: return "Par! Well done!"
        case -1: return "Bogey. Good effort!"
        case -2: return "Double Bogey"
        default: return "Solved!"
        }
    }

    // MARK: - Helper Methods
    public func isValidTransformation(from word1: String, to word2: String) -> Bool {
        guard word1.count == word2.count else { return false }

        let chars1 = Array(word1)
        let chars2 = Array(word2)
        var diffCount = 0

        for i in 0..<chars1.count {
            if chars1[i] != chars2[i] {
                diffCount += 1
            }
        }

        return diffCount == 1
    }

    public func findShortestPath(from start: String, to end: String, maxDepth: Int = .max) -> [String]? {
        puzzleGraph?.shortestPath(from: start, to: end, maxDepth: maxDepth)
    }

    // MARK: - Computed Properties
    public var canFlip: Bool {
        return canPlay && wordChain.count == 2
    }

    public var canUndo: Bool {
        return canPlay && wordChain.count > 2
    }

    public var canGetHint: Bool {
        return canPlay && hintsUsed < Constants.maxHints && !hints.contains(nextHintWord ?? "")
    }

    public var optimalPathString: String {
        return optimalPath.joined(separator: " → ")
    }

    /// The word the user is currently building from (for smart keyboard filtering)
    public var sourceWordForInput: String {
        guard wordChain.count >= 2 else { return "" }
        return wordChain[wordChain.count - 2]
    }
}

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
}

/// Default storage using UserDefaults
public class UserDefaultsStorage: GameSettingsStorage {
    private static let difficultyKey = "WordGolf.difficulty"
    private static let advancedModeKey = "WordGolf.advancedMode"
    private static let highScoreKey = "WordGolf.highScore"

    public init() {}

    public func loadDifficulty() -> DifficultyLevel? {
        let savedValue = UserDefaults.standard.integer(forKey: Self.difficultyKey)
        if savedValue > 0 {
            return DifficultyLevel(rawValue: savedValue)
        }
        return nil
    }

    public func saveDifficulty(_ level: DifficultyLevel) {
        UserDefaults.standard.set(level.rawValue, forKey: Self.difficultyKey)
    }

    public func loadAdvancedMode() -> Bool {
        return UserDefaults.standard.bool(forKey: Self.advancedModeKey)
    }

    public func saveAdvancedMode(_ enabled: Bool) {
        UserDefaults.standard.set(enabled, forKey: Self.advancedModeKey)
    }

    public func loadHighScore() -> Int {
        return UserDefaults.standard.integer(forKey: Self.highScoreKey)
    }

    public func saveHighScore(_ score: Int) {
        UserDefaults.standard.set(score, forKey: Self.highScoreKey)
    }
}

@MainActor
public class GameModel: ObservableObject {
    // MARK: - Constants
    private enum Constants {
        static let wordLength = 4
        static let maxChallengeAttempts = 100
        static let maxFallbackAttempts = 1000
        static let maxBfsDepth = 10
        static let maxHints = 2
        static let minGuessCount = 2  // Minimum 2 guesses required (Par 4)
    }

    // MARK: - Published Properties
    @Published public var wordChain: [String] = []
    @Published public var currentWord: String = ""
    @Published public var targetWord: String = ""
    @Published public var gameWon: Bool = false
    @Published public var gaveUp: Bool = false
    @Published public var statusMessage: String = ""
    @Published public var hints: [String] = []
    @Published public var hintsUsed: Int = 0
    @Published public var currentInput: String = ""
    @Published public var isLoading: Bool = false  // Start false - we show cached puzzle immediately
    @Published public var dictionariesLoaded: Bool = false
    @Published public var difficulty: DifficultyLevel {
        didSet {
            storage?.saveDifficulty(difficulty)
        }
    }
    @Published public var advancedMode: Bool {
        didSet {
            storage?.saveAdvancedMode(advancedMode)
        }
    }
    @Published public var highScore: Int {
        didSet {
            storage?.saveHighScore(highScore)
        }
    }
    @Published public var lastScore: Int = 0

    // MARK: - Solver Properties
    @Published public var solverFoundPath: [String]?
    @Published public var solverErrorMessage: String?
    @Published public var solverIsSearching: Bool = false
    private var solverSearchTask: Task<Void, Never>?

    // MARK: - Private Properties
    // Basic words - used for puzzle generation in Normal mode
    private var basicDictionary: Set<String> = []
    private var basicWordsArray: [String] = []
    private var basicNeighborsMap: [String: [String]] = [:]

    // Advanced words - used for validation in Normal mode, everything in Advanced mode
    private var advancedDictionary: Set<String> = []
    private var advancedWordsArray: [String] = []
    private var advancedNeighborsMap: [String: [String]] = [:]

    private(set) public var optimalPath: [String] = []
    private var storage: GameSettingsStorage?

    // MARK: - Initialization
    public init(storage: GameSettingsStorage? = UserDefaultsStorage()) {
        self.storage = storage
        self.difficulty = storage?.loadDifficulty() ?? .four
        self.advancedMode = storage?.loadAdvancedMode() ?? false
        self.highScore = storage?.loadHighScore() ?? 0

        // Load dictionaries immediately (fast - uses pre-computed binary plists)
        loadDictionariesSynchronously()

        // Generate a random puzzle
        generateNewPuzzle()
    }

    /// Load dictionaries synchronously (fast - uses pre-computed binary plists)
    private func loadDictionariesSynchronously() {
        guard !dictionariesLoaded else { return }

        // Load precomputed neighbor maps from binary plist
        if let url = WordListResources.basicNeighborsURL {
            basicNeighborsMap = WordListResources.loadNeighbors(from: url)
        }

        if let url = WordListResources.advancedNeighborsURL {
            advancedNeighborsMap = WordListResources.loadNeighbors(from: url)
        }

        // Derive word lists from neighbor map keys
        basicDictionary = Set(basicNeighborsMap.keys)
        basicWordsArray = basicNeighborsMap.keys.sorted()
        advancedDictionary = Set(advancedNeighborsMap.keys)
        advancedWordsArray = advancedNeighborsMap.keys.sorted()
        dictionariesLoaded = true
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
        guard !puzzleWordsArray.isEmpty else { return }

        var path: [String]?
        var start = ""
        var end = ""
        let maxSteps = difficulty.rawValue
        let minSteps = Constants.minGuessCount

        // Try to find a path that fits the difficulty constraint
        var attempts = 0
        while path == nil && attempts < Constants.maxChallengeAttempts {
            start = puzzleWordsArray.randomElement()!
            end = puzzleWordsArray.randomElement()!

            if start != end {
                if let foundPath = findShortestPath(from: start, to: end, using: puzzleNeighborsMap),
                   isValidPath(foundPath) {
                    let guessCount = foundPath.count - 2
                    if guessCount >= minSteps && guessCount <= maxSteps {
                        path = foundPath
                    }
                }
            }
            attempts += 1
        }

        // Fallback: find any path with minimum steps
        if path == nil {
            var fallbackAttempts = 0
            while path == nil && fallbackAttempts < Constants.maxFallbackAttempts {
                start = puzzleWordsArray.randomElement()!
                end = puzzleWordsArray.randomElement()!
                if start != end {
                    if let foundPath = findShortestPath(from: start, to: end, using: puzzleNeighborsMap),
                       isValidPath(foundPath) {
                        let guessCount = foundPath.count - 2
                        if guessCount >= minSteps {
                            path = foundPath
                        }
                    }
                }
                fallbackAttempts += 1
            }
        }

        // Last resort: find ANY valid path
        if path == nil {
            var lastResortAttempts = 0
            while path == nil && lastResortAttempts < Constants.maxFallbackAttempts {
                start = puzzleWordsArray.randomElement()!
                end = puzzleWordsArray.randomElement()!
                if start != end {
                    if let foundPath = findShortestPath(from: start, to: end, using: puzzleNeighborsMap),
                       isValidPath(foundPath) {
                        path = foundPath
                    }
                }
                lastResortAttempts += 1
            }
        }

        guard let finalPath = path, finalPath.count >= 2 else {
            print("Warning: Could not generate a valid puzzle")
            return
        }

        // Final safety check - this should never fail if isValidPath works correctly
        assert(isValidPath(finalPath), "Generated puzzle path is invalid!")

        currentWord = finalPath.first!
        targetWord = finalPath.last!
        optimalPath = finalPath
        wordChain = [currentWord, targetWord]
        gameWon = false
        gaveUp = false
        statusMessage = ""
        hints = []
        hintsUsed = 0
        currentInput = ""
        lastScore = 0
    }


    // MARK: - Current Mode Accessors

    /// Dictionary used for puzzle generation (basic in Normal mode, advanced in Advanced mode)
    private var puzzleDictionary: Set<String> {
        return advancedMode ? advancedDictionary : basicDictionary
    }

    /// Words array for puzzle generation
    private var puzzleWordsArray: [String] {
        return advancedMode ? advancedWordsArray : basicWordsArray
    }

    /// Neighbors map for puzzle generation and pathfinding
    private var puzzleNeighborsMap: [String: [String]] {
        return advancedMode ? advancedNeighborsMap : basicNeighborsMap
    }

    /// Dictionary used for word validation (advanced words allowed in Normal mode)
    public var validationDictionary: Set<String> {
        return advancedDictionary.isEmpty ? basicDictionary : advancedDictionary
    }

    /// Neighbors map for validation (uses advanced dictionary to find shortcuts)
    private var validationNeighborsMap: [String: [String]] {
        return advancedDictionary.isEmpty ? basicNeighborsMap : advancedNeighborsMap
    }

    // MARK: - Game Logic
    public func newChallenge() {
        generateNewPuzzle()
    }

    public func setDifficulty(_ level: DifficultyLevel) {
        difficulty = level
        newChallenge()
    }

    public func setAdvancedMode(_ enabled: Bool) {
        advancedMode = enabled
        newChallenge()
    }

    public func submitWord(_ guess: String) {
        let word = guess.lowercased().trimmingCharacters(in: .whitespaces)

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
        gameWon = true
        gaveUp = !won
        statusMessage = ""

        if won {
            lastScore = calculateScore()
            if lastScore > highScore {
                highScore = lastScore
            }
        }
    }

    public func undo() {
        guard wordChain.count > 2 else { return }
        wordChain.remove(at: wordChain.count - 2)
        statusMessage = ""
    }

    public func flipDirection() {
        guard wordChain.count == 2 else { return }

        swap(&currentWord, &targetWord)
        if let path = findShortestPath(from: currentWord, to: targetWord, using: puzzleNeighborsMap) {
            optimalPath = path
        }
        wordChain = [currentWord, targetWord]
    }

    public func getHint() {
        guard hintsUsed < Constants.maxHints else { return }

        let validHintWords = optimalPath.dropFirst().dropLast()
        let remainingWords = validHintWords.filter { !wordChain.contains($0) && !hints.contains($0) }

        guard let hintWord = remainingWords.randomElement() else { return }

        hints.append(hintWord)
        hintsUsed += 1
    }

    public func giveUp() {
        gaveUp = true
        gameWon = true
        lastScore = 0
    }

    // MARK: - Solver Logic
    public func findPathForSolver(from start: String, to end: String, useAdvanced: Bool) {
        // Cancel any existing search and reset state
        resetSolver()

        solverIsSearching = true

        // Capture values on main actor before entering detached task
        let dictionary = useAdvanced ? advancedDictionary : basicDictionary
        let neighborsMap = useAdvanced ? advancedNeighborsMap : basicNeighborsMap
        let dictionaryName = useAdvanced ? "advanced" : "basic"

        solverSearchTask = Task.detached(priority: .userInitiated) { [dictionary, neighborsMap] in
            // Validate words
            guard dictionary.contains(start) else {
                await self.updateSolverError(message: "'\(start)' is not in the \(dictionaryName) dictionary.")
                return
            }
            guard dictionary.contains(end) else {
                await self.updateSolverError(message: "'\(end)' is not in the \(dictionaryName) dictionary.")
                return
            }

            // Early exit for same word
            if start == end {
                await self.updateSolverPath(path: [start])
                return
            }

            // Check for cancellation before starting the potentially long search
            guard !Task.isCancelled else { return }

            // Perform BFS inline to avoid actor isolation issues
            if let path = Self.bfsPath(from: start, to: end, using: neighborsMap) {
                // Check for cancellation after search completes
                guard !Task.isCancelled else { return }
                await self.updateSolverPath(path: path)
            } else {
                guard !Task.isCancelled else { return }
                await self.updateSolverError(message: "No path exists between '\(start)' and '\(end)'.")
            }
        }
    }

    /// Static BFS for solver - nonisolated to allow calling from detached Task
    private nonisolated static func bfsPath(from start: String, to end: String, using neighborsMap: [String: [String]], maxDepth: Int = 10) -> [String]? {
        var parent: [String: String?] = [start: nil]
        var queue: [String] = [start]
        var currentDepth = 0
        var nodesAtCurrentDepth = 1
        var nodesAtNextDepth = 0

        while !queue.isEmpty && currentDepth <= maxDepth {
            let current = queue.removeFirst()
            nodesAtCurrentDepth -= 1

            if current == end {
                // Reconstruct path from parent pointers
                var path: [String] = []
                var node: String? = end
                while let n = node {
                    path.append(n)
                    node = parent[n] ?? nil
                }
                return path.reversed()
            }

            if let neighbors = neighborsMap[current] {
                for neighbor in neighbors where parent[neighbor] == nil {
                    parent[neighbor] = current
                    queue.append(neighbor)
                    nodesAtNextDepth += 1
                }
            }

            if nodesAtCurrentDepth == 0 {
                currentDepth += 1
                nodesAtCurrentDepth = nodesAtNextDepth
                nodesAtNextDepth = 0
            }
        }

        return nil
    }

    public func resetSolver() {
        solverSearchTask?.cancel()
        solverSearchTask = nil
        solverFoundPath = nil
        solverErrorMessage = nil
        solverIsSearching = false
    }

    @MainActor
    private func updateSolverPath(path: [String]) {
        solverFoundPath = path
        solverIsSearching = false
        solverErrorMessage = nil
    }

    @MainActor
    private func updateSolverError(message: String) {
        solverErrorMessage = message
        solverIsSearching = false
        solverFoundPath = nil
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
        let par = par
        let swings = userSwings

        var score: Int

        if advancedMode {
            // Advanced mode: always 2x Par, no bonuses or penalties
            score = par * 2
        } else {
            // Normal mode
            if swings <= par {
                // At or under par - bonus for each swing under par
                let bonus = par - swings
                score = par + bonus
            } else {
                // Over par - penalty for each extra swing
                let penalty = swings - par
                score = max(1, par - penalty)
            }
        }

        // Subtract 1 point for each hint used
        score = max(1, score - hintsUsed)

        return score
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

    /// BFS using parent pointers for O(V) memory instead of O(V * path_length)
    public func findShortestPath(from start: String, to end: String, maxDepth: Int = 10) -> [String]? {
        // Use the puzzle neighbors map for pathfinding during puzzle generation
        return findShortestPath(from: start, to: end, using: puzzleNeighborsMap, maxDepth: maxDepth)
    }

    private func findShortestPath(from start: String, to end: String, using neighborsMap: [String: [String]], maxDepth: Int = 10) -> [String]? {
        // Use parent pointers instead of storing full paths to reduce memory allocations
        var parent: [String: String?] = [start: nil]
        var queue: [String] = [start]
        var currentDepth = 0
        var nodesAtCurrentDepth = 1
        var nodesAtNextDepth = 0

        while !queue.isEmpty && currentDepth <= maxDepth {
            let current = queue.removeFirst()
            nodesAtCurrentDepth -= 1

            if current == end {
                // Reconstruct path from parent pointers
                return reconstructPath(from: start, to: end, parent: parent)
            }

            if let neighbors = neighborsMap[current] {
                for neighbor in neighbors where parent[neighbor] == nil {
                    parent[neighbor] = current
                    queue.append(neighbor)
                    nodesAtNextDepth += 1
                }
            }

            if nodesAtCurrentDepth == 0 {
                currentDepth += 1
                nodesAtCurrentDepth = nodesAtNextDepth
                nodesAtNextDepth = 0
            }
        }

        return nil
    }

    /// Reconstruct path from parent pointers
    private func reconstructPath(from start: String, to end: String, parent: [String: String?]) -> [String] {
        var path: [String] = []
        var current: String? = end

        while let node = current {
            path.append(node)
            current = parent[node] ?? nil
        }

        return path.reversed()
    }

    // MARK: - Computed Properties
    public var canFlip: Bool {
        return wordChain.count == 2
    }

    public var canUndo: Bool {
        return wordChain.count > 2 && !gameWon
    }

    public var canGetHint: Bool {
        let remainingHints = optimalPath.dropFirst().dropLast().filter { !wordChain.contains($0) }
        return !gameWon && hintsUsed < Constants.maxHints && !remainingHints.isEmpty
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

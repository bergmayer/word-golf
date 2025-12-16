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
    private static let cachedPuzzleKey = "WordGolf.cachedPuzzle"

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

    public func loadCachedPuzzle() -> CachedPuzzle? {
        guard let data = UserDefaults.standard.data(forKey: Self.cachedPuzzleKey) else { return nil }
        return try? JSONDecoder().decode(CachedPuzzle.self, from: data)
    }

    public func saveCachedPuzzle(_ puzzle: CachedPuzzle) {
        if let data = try? JSONEncoder().encode(puzzle) {
            UserDefaults.standard.set(data, forKey: Self.cachedPuzzleKey)
        }
    }
}

/// Cached puzzle data for instant launch
public struct CachedPuzzle: Codable {
    public let startWord: String
    public let targetWord: String
    public let optimalPath: [String]
    public let difficulty: Int
    public let advancedMode: Bool

    public init(startWord: String, targetWord: String, optimalPath: [String], difficulty: Int, advancedMode: Bool) {
        self.startWord = startWord
        self.targetWord = targetWord
        self.optimalPath = optimalPath
        self.difficulty = difficulty
        self.advancedMode = advancedMode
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

    // MARK: - Pre-generated Puzzles (for first launch)
    // Real puzzles pre-computed using basic dictionary - verified paths
    private static let preGeneratedPuzzles: [CachedPuzzle] = [
        CachedPuzzle(startWord: "cold", targetWord: "warm", optimalPath: ["cold", "cord", "card", "ward", "warm"], difficulty: 4, advancedMode: false),
        CachedPuzzle(startWord: "head", targetWord: "tail", optimalPath: ["head", "heal", "hell", "hall", "hail", "tail"], difficulty: 4, advancedMode: false),
        CachedPuzzle(startWord: "love", targetWord: "hate", optimalPath: ["love", "cove", "cave", "have", "hate"], difficulty: 4, advancedMode: false),
        CachedPuzzle(startWord: "book", targetWord: "read", optimalPath: ["book", "boot", "boat", "beat", "bead", "read"], difficulty: 4, advancedMode: false),
        CachedPuzzle(startWord: "work", targetWord: "rest", optimalPath: ["work", "pork", "port", "post", "pest", "rest"], difficulty: 4, advancedMode: false),
        CachedPuzzle(startWord: "slow", targetWord: "fast", optimalPath: ["slow", "flow", "flaw", "flat", "fiat", "fist", "fast"], difficulty: 4, advancedMode: false),
        CachedPuzzle(startWord: "fish", targetWord: "bird", optimalPath: ["fish", "fist", "mist", "mint", "mind", "bind", "bird"], difficulty: 4, advancedMode: false),
        CachedPuzzle(startWord: "fire", targetWord: "cold", optimalPath: ["fire", "fore", "core", "cole", "cold"], difficulty: 4, advancedMode: false),
        CachedPuzzle(startWord: "hand", targetWord: "foot", optimalPath: ["hand", "band", "bond", "fond", "font", "foot"], difficulty: 4, advancedMode: false),
        CachedPuzzle(startWord: "word", targetWord: "game", optimalPath: ["word", "cord", "card", "care", "came", "game"], difficulty: 4, advancedMode: false),
        CachedPuzzle(startWord: "find", targetWord: "lose", optimalPath: ["find", "fine", "line", "lone", "lose"], difficulty: 4, advancedMode: false),
        CachedPuzzle(startWord: "ship", targetWord: "boat", optimalPath: ["ship", "chip", "chap", "chat", "coat", "boat"], difficulty: 4, advancedMode: false),
        CachedPuzzle(startWord: "gold", targetWord: "dust", optimalPath: ["gold", "bold", "bolt", "belt", "best", "bust", "dust"], difficulty: 4, advancedMode: false),
        CachedPuzzle(startWord: "wine", targetWord: "beer", optimalPath: ["wine", "pine", "pins", "pies", "pier", "peer", "beer"], difficulty: 4, advancedMode: false),
        CachedPuzzle(startWord: "door", targetWord: "gate", optimalPath: ["door", "doom", "dorm", "form", "farm", "fare", "fate", "gate"], difficulty: 4, advancedMode: false),
    ]

    private static func randomPreGeneratedPuzzle() -> CachedPuzzle {
        return preGeneratedPuzzles.randomElement() ?? preGeneratedPuzzles[0]
    }

    // MARK: - Initialization
    public init(storage: GameSettingsStorage? = UserDefaultsStorage()) {
        self.storage = storage
        self.difficulty = storage?.loadDifficulty() ?? .four
        self.advancedMode = storage?.loadAdvancedMode() ?? false
        self.highScore = storage?.loadHighScore() ?? 0

        // INSTANT: Load cached puzzle or use default - NO async, NO loading, NO background tasks
        let userDefaultsStorage = storage as? UserDefaultsStorage
        if let cached = userDefaultsStorage?.loadCachedPuzzle(),
           cached.difficulty == difficulty.rawValue,
           cached.advancedMode == advancedMode {
            // Use cached puzzle
            currentWord = cached.startWord
            targetWord = cached.targetWord
            optimalPath = cached.optimalPath
            wordChain = [cached.startWord, cached.targetWord]
        } else {
            // First launch or settings changed - use random pre-generated puzzle
            let puzzle = Self.randomPreGeneratedPuzzle()
            currentWord = puzzle.startWord
            targetWord = puzzle.targetWord
            optimalPath = puzzle.optimalPath
            wordChain = [puzzle.startWord, puzzle.targetWord]
        }

        // Do NOT start any background loading here
        // Dictionaries will be loaded on-demand when user requests a new puzzle
    }

    /// Load dictionaries synchronously - called on-demand when user requests new puzzle
    /// Only loads precomputed binary plist neighbor maps - word lists derived from keys
    private func loadDictionariesSynchronously() {
        // Load precomputed neighbor maps from binary plist (very fast)
        if let url = WordListResources.basicNeighborsURL {
            basicNeighborsMap = WordListResources.loadNeighbors(from: url)
        }

        if let url = WordListResources.advancedNeighborsURL {
            advancedNeighborsMap = WordListResources.loadNeighbors(from: url)
        }

        // Derive word lists from neighbor map keys (no separate file loading needed)
        basicDictionary = Set(basicNeighborsMap.keys)
        basicWordsArray = basicNeighborsMap.keys.sorted()
        advancedDictionary = Set(advancedNeighborsMap.keys)
        advancedWordsArray = advancedNeighborsMap.keys.sorted()
        dictionariesLoaded = true
    }

    /// Cache current puzzle for next launch
    private func cachePuzzle() {
        guard let userDefaultsStorage = storage as? UserDefaultsStorage else { return }
        let puzzle = CachedPuzzle(
            startWord: currentWord,
            targetWord: targetWord,
            optimalPath: optimalPath,
            difficulty: difficulty.rawValue,
            advancedMode: advancedMode
        )
        userDefaultsStorage.saveCachedPuzzle(puzzle)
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
    private var validationDictionary: Set<String> {
        return advancedDictionary.isEmpty ? basicDictionary : advancedDictionary
    }

    /// Neighbors map for validation (uses advanced dictionary to find shortcuts)
    private var validationNeighborsMap: [String: [String]] {
        return advancedDictionary.isEmpty ? basicNeighborsMap : advancedNeighborsMap
    }

    // MARK: - Game Logic
    public func newChallenge() {
        // Load dictionaries on-demand if not already loaded
        if !dictionariesLoaded {
            isLoading = true
            loadDictionariesSynchronously()
            isLoading = false
        }

        guard !puzzleWordsArray.isEmpty else {
            // No words available - keep current puzzle
            return
        }

        var path: [String]?
        var start = ""
        var end = ""
        let maxSteps = difficulty.rawValue
        let minSteps = Constants.minGuessCount  // Minimum 2 guesses required

        // Keep trying until we find a path that fits the difficulty constraint
        var attempts = 0
        while path == nil && attempts < Constants.maxChallengeAttempts {
            start = puzzleWordsArray.randomElement()!
            end = puzzleWordsArray.randomElement()!

            if start != end {
                if let foundPath = findShortestPath(from: start, to: end, using: puzzleNeighborsMap) {
                    let guessCount = foundPath.count - 2
                    // Path must have at least minSteps and at most maxSteps guesses
                    if guessCount >= minSteps && guessCount <= maxSteps {
                        path = foundPath
                    }
                }
            }
            attempts += 1
        }

        // Fallback: if we couldn't find a path within difficulty, find any path with minimum steps
        if path == nil {
            var fallbackAttempts = 0
            while path == nil && fallbackAttempts < Constants.maxFallbackAttempts {
                start = puzzleWordsArray.randomElement()!
                end = puzzleWordsArray.randomElement()!
                if start != end {
                    if let foundPath = findShortestPath(from: start, to: end, using: puzzleNeighborsMap) {
                        let guessCount = foundPath.count - 2
                        // Still enforce minimum steps in fallback
                        if guessCount >= minSteps {
                            path = foundPath
                        }
                    }
                }
                fallbackAttempts += 1
            }
        }

        // Final fallback: if still no path meeting requirements, find ANY valid path
        // This should be extremely rare with a decent dictionary
        if path == nil {
            var lastResortAttempts = 0
            while path == nil && lastResortAttempts < Constants.maxFallbackAttempts {
                start = puzzleWordsArray.randomElement()!
                end = puzzleWordsArray.randomElement()!
                if start != end {
                    path = findShortestPath(from: start, to: end, using: puzzleNeighborsMap)
                }
                lastResortAttempts += 1
            }
        }

        // Safety check - should never happen with a decent dictionary
        guard let finalPath = path, finalPath.count >= 2 else {
            print("Warning: Could not generate a valid puzzle")
            return
        }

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

        // Cache this puzzle for instant launch next time
        cachePuzzle()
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

        // Load dictionaries on-demand if not already loaded (for word validation)
        if !dictionariesLoaded {
            loadDictionariesSynchronously()
        }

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
    public var userGuessCount: Int {
        return max(0, wordChain.count - 2)
    }

    public var optimalGuessCount: Int {
        return max(0, optimalPath.count - 2)
    }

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
}

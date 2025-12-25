import Foundation

/// Logic for smart keyboard filtering based on divergence from source word
public enum KeyboardLogic {

    /// All 26 lowercase letters
    public static let allLetters: Set<Character> = Set("abcdefghijklmnopqrstuvwxyz")

    /// Computes which letters are allowed for the next character position
    /// based on the divergence-based filtering algorithm.
    ///
    /// This enforces the "one letter change" rule without revealing whether
    /// the resulting word is valid (user finds out when they submit).
    ///
    /// - Parameters:
    ///   - currentInput: The characters typed so far (lowercase)
    ///   - sourceWord: The word the user is transforming from (lowercase)
    /// - Returns: Set of allowed characters for the next position
    public static func allowedLetters(
        currentInput: String,
        sourceWord: String
    ) -> Set<Character> {
        let nextPos = currentInput.count

        // If we've typed a complete word, no more letters allowed
        guard nextPos < sourceWord.count else {
            return []
        }

        // Check if current input matches the source word prefix
        let sourcePrefix = String(sourceWord.prefix(currentInput.count))
        let isMatching = currentInput == sourcePrefix

        if isMatching {
            // Matching state: user can still choose any position to change
            // All 26 letters are allowed
            return allLetters
        } else {
            // Diverged state: we've already changed one letter,
            // so remaining letters must match sourceWord exactly
            // (enforces one-letter-change rule without revealing word validity)
            let sourceChars = Array(sourceWord)
            let nextChar = sourceChars[nextPos]
            return [nextChar]
        }
    }
}

#!/usr/bin/env swift
//
// generate_neighbors.swift
// Precomputes neighbor maps for Word Golf dictionaries
// Outputs binary plist format for fast loading on iOS/macOS
//
// Usage: swift scripts/generate_neighbors.swift
// Run from the repository root directory
//

import Foundation

enum GenerationError: Error {
    case emptyDictionary(String)
}

func loadWords(from path: String) throws -> [String] {
    let content = try String(contentsOfFile: path, encoding: .utf8)
    let words = content.components(separatedBy: .newlines)
        .map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
        .filter { $0.utf8.count == 4 && $0.utf8.allSatisfy { (97...122).contains($0) } }
    guard !words.isEmpty else { throw GenerationError.emptyDictionary(path) }
    return words
}

func computeNeighbors(for dictionary: Set<String>) -> [String: [String]] {
    var neighborsMap: [String: [String]] = [:]
    let alphabet = "abcdefghijklmnopqrstuvwxyz"

    for word in dictionary {
        var neighbors: [String] = []
        let chars = Array(word)

        for i in 0..<chars.count {
            for newChar in alphabet {
                if newChar != chars[i] {
                    var newChars = chars
                    newChars[i] = newChar
                    let candidate = String(newChars)

                    if dictionary.contains(candidate) {
                        neighbors.append(candidate)
                    }
                }
            }
        }

        // Sort neighbors for consistent output
        neighborsMap[word] = neighbors.sorted()
    }

    return neighborsMap
}

// Load and serialize both dictionaries before touching either output.
let basePath = "Packages/WordGolfCore/Sources/WordGolfCore/Resources"
do {
    let maps = try ["basic", "advanced"].map { mode -> (String, Data, Int) in
        let words = try loadWords(from: "\(basePath)/words_\(mode).txt")
        let map = computeNeighbors(for: Set(words))
        let data = try PropertyListSerialization.data(fromPropertyList: map, format: .binary, options: 0)
        return (mode, data, map.count)
    }
    for (mode, data, count) in maps {
        try data.write(to: URL(fileURLWithPath: "\(basePath)/neighbors_\(mode).plist"), options: .atomic)
        print("Saved \(count) entries for \(mode)")
    }
} catch {
    FileHandle.standardError.write(Data("Neighbor generation failed: \(error)\n".utf8))
    exit(1)
}

#!/usr/bin/env swift
//
// generate_neighbors.swift
// Precomputes neighbor maps for Word Golf dictionaries
// Outputs binary plist format for fast loading on iOS/macOS
//
// Usage: swift generate_neighbors.swift
// Run from the word_golf root directory
//

import Foundation

func loadWords(from path: String) -> [String] {
    guard let content = try? String(contentsOfFile: path, encoding: .utf8) else {
        print("Error: Could not read file at \(path)")
        return []
    }

    return content
        .components(separatedBy: .newlines)
        .map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
        .filter { !$0.isEmpty && $0.count == 4 }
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

func saveAsBinaryPlist(_ map: [String: [String]], to path: String) {
    do {
        let data = try PropertyListSerialization.data(
            fromPropertyList: map,
            format: .binary,
            options: 0
        )
        try data.write(to: URL(fileURLWithPath: path))

        let fileSize = Double(data.count) / 1024.0
        print("Saved \(map.count) entries to \(path)")
        print("  File size: \(String(format: "%.1f", fileSize)) KB")
    } catch {
        print("Error saving plist: \(error)")
    }
}

// Main
print("Word Golf Neighbor Map Generator (Binary Plist)")
print("================================================\n")

let basePath = "Packages/WordGolfCore/Sources/WordGolfCore/Resources"

// Process basic dictionary
print("Processing basic dictionary...")
let basicWords = loadWords(from: "\(basePath)/words_basic.txt")
print("  Loaded \(basicWords.count) words")

let basicDict = Set(basicWords)
let basicNeighbors = computeNeighbors(for: basicDict)

let totalBasicNeighbors = basicNeighbors.values.reduce(0) { $0 + $1.count }
let avgBasicNeighbors = Double(totalBasicNeighbors) / Double(basicNeighbors.count)
print("  Total neighbor relationships: \(totalBasicNeighbors)")
print("  Average neighbors per word: \(String(format: "%.1f", avgBasicNeighbors))")

saveAsBinaryPlist(basicNeighbors, to: "\(basePath)/neighbors_basic.plist")

// Process advanced dictionary
print("\nProcessing advanced dictionary...")
let advancedWords = loadWords(from: "\(basePath)/words_advanced.txt")
print("  Loaded \(advancedWords.count) words")

let advancedDict = Set(advancedWords)
let advancedNeighbors = computeNeighbors(for: advancedDict)

let totalAdvancedNeighbors = advancedNeighbors.values.reduce(0) { $0 + $1.count }
let avgAdvancedNeighbors = Double(totalAdvancedNeighbors) / Double(advancedNeighbors.count)
print("  Total neighbor relationships: \(totalAdvancedNeighbors)")
print("  Average neighbors per word: \(String(format: "%.1f", avgAdvancedNeighbors))")

saveAsBinaryPlist(advancedNeighbors, to: "\(basePath)/neighbors_advanced.plist")

print("\nDone! Binary plist files are much faster to load than JSON.")

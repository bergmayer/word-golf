import Foundation

/// Immutable dictionary graph shared by generation and the solver.
struct WordGraph: Sendable {
    let neighbors: [String: [String]]
    let words: Set<String>
    let sortedWords: [String]

    init?(neighbors: [String: [String]]) {
        guard !neighbors.isEmpty else { return nil }
        let wordBytes = Dictionary(uniqueKeysWithValues: neighbors.keys.map { ($0, Array($0.utf8)) })
        guard wordBytes.values.allSatisfy({ $0.count == 4 && $0.allSatisfy { (97...122).contains($0) } }) else {
            return nil
        }
        for (word, adjacent) in neighbors {
            guard Set(adjacent).count == adjacent.count else { return nil }
            for neighbor in adjacent {
                guard let other = wordBytes[neighbor],
                      zip(wordBytes[word]!, other).filter({ $0 != $1 }).count == 1,
                      neighbors[neighbor]?.contains(word) == true else { return nil }
            }
        }
        self.neighbors = neighbors
        self.words = Set(neighbors.keys)
        self.sortedWords = neighbors.keys.sorted()
    }

    static func load(from url: URL?) -> WordGraph? {
        guard let url else { return nil }
        return WordGraph(neighbors: WordListResources.loadNeighbors(from: url))
    }

    struct SearchTree {
        let start: String
        var parent: [String: String]
        var distance: [String: Int]
        var visited: [String]

        func path(to end: String) -> [String]? {
            guard distance[end] != nil else { return nil }
            var path = [end]
            var current = end
            while current != start {
                guard let previous = parent[current] else { return nil }
                path.append(previous)
                current = previous
            }
            return path.reversed()
        }
    }

    /// A queue cursor avoids the repeated array shifts of removeFirst().
    private func search(from start: String, to end: String? = nil, maxDepth: Int, excluding: Set<String> = [],
                        isCancelled: () -> Bool = { false }) -> SearchTree? {
        guard words.contains(start), maxDepth >= 0 else { return nil }
        var tree = SearchTree(start: start, parent: [:], distance: [start: 0], visited: [start])
        var head = 0
        while head < tree.visited.count {
            guard !isCancelled() else { return nil }
            let current = tree.visited[head]
            head += 1
            if current == end { break }
            let depth = tree.distance[current]!
            guard depth < maxDepth else { continue }
            for next in neighbors[current] ?? [] where tree.distance[next] == nil && !excluding.contains(next) {
                tree.parent[next] = current
                tree.distance[next] = depth + 1
                tree.visited.append(next)
            }
        }
        return tree
    }

    func shortestPath(from start: String, to end: String, maxDepth: Int = .max, excluding: Set<String> = [],
                      isCancelled: () -> Bool = { false }) -> [String]? {
        guard words.contains(end) else { return nil }
        return search(from: start, to: end, maxDepth: maxDepth, excluding: excluding, isCancelled: isCancelled)?.path(to: end)
    }

    /// Select only endpoints whose shortest distance satisfies the chosen rules.
    /// Try each start at most once; disconnected words never relax the constraints.
    func puzzle<R: RandomNumberGenerator>(minSwings: Int, maxSwings: Int, endpoints: Set<String>? = nil, using random: inout R) -> [String]? {
        guard minSwings >= 0, maxSwings >= minSwings else { return nil }
        let maxDepth = maxSwings == .max ? Int.max : maxSwings + 1
        let eligible = endpoints.map { words.intersection($0) } ?? words
        for start in sortedWords.filter({ eligible.contains($0) }).shuffled(using: &random) {
            guard let tree = search(from: start, maxDepth: maxDepth) else { continue }
            let candidates = tree.visited.filter { word in
                let distance = tree.distance[word]!
                return eligible.contains(word) && distance > 0 && distance - 1 >= minSwings
            }
            if let end = candidates.randomElement(using: &random) {
                return tree.path(to: end)
            }
        }
        return nil
    }
}

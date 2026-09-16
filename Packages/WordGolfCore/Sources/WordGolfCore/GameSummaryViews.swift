import SwiftUI

/// Shared result presentation for both apps.
public struct GameResultView: View {
    @ObservedObject private var game: GameModel

    public init(game: GameModel) { self.game = game }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                path(title: "Par", words: game.optimalPath)
                path(title: "Shortest",
                     words: game.shortestSolution)
                path(title: game.gaveUp ? "Your Path (unfinished)" : "Your Path",
                     words: game.gaveUp ? Array(game.wordChain.dropLast()) : game.wordChain)
                if game.gaveUp {
                    Text("Puzzle ended without a score.")
                } else {
                    Text("Score: \(game.lastScore)")
                        .font(.subheadline.bold())
                }
            }
            .foregroundStyle(WordGolfColors.typewriterBrown)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(WordGolfColors.indexCard.opacity(0.95), in: RoundedRectangle(cornerRadius: 8))
        }
    }

    private func path(title: String, words: [String]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.headline)
            Text(words.map { $0.uppercased() }.joined(separator: " → "))
                .font(.custom("American Typewriter", size: 16))
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
    }
}

public struct GameStatisticsView: View {
    @ObservedObject private var game: GameModel
    @Environment(\.dismiss) private var dismiss

    public init(game: GameModel) { self.game = game }

    public var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Statistics").font(.title2.bold())
                Spacer()
                Button("Done") { dismiss() }
            }
            .padding()
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    statistics("Normal", game.statistics.normal)
                    statistics("Advanced", game.statistics.advanced)
                    Text("At or below par is the percentage of solved puzzles completed within par. Hints deduct points but do not add swings. Hint-free counts solved puzzles with no hints.")
                        .font(.caption)
                    if game.statistics.earlierOverallBest > 0 {
                        Text("Earlier overall high score: \(game.statistics.earlierOverallBest). Earlier records did not distinguish modes; the separate statistics start with this update.")
                            .font(.caption)
                    }
                }
                .padding()
            }
        }
        .foregroundStyle(WordGolfColors.typewriterBrown)
        .background(WordGolfColors.indexCard)
        #if os(macOS)
        .frame(minWidth: 440, minHeight: 480)
        #endif
    }

    private func statistics(_ title: String, _ stats: ModeStatistics) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline)
            row("Puzzles solved", "\(stats.solved)")
            row("At or below par", stats.atOrBelowParPercentage.map { "\($0)%" } ?? "—")
            row("Hint-free completions", "\(stats.hintFree)")
            row("High score", "\(stats.highScore)")
        }
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
            Spacer()
            Text(value).monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}

//
//  WordLadderView_iOS.swift
//  WordGolf-iOS
//
//  Word ladder display components for iOS
//

import SwiftUI
import WordGolfCore

// MARK: - Word Ladder View

struct WordLadderView: View {
    let wordChain: [String]
    let targetWord: String
    let isComplete: Bool
    let gaveUp: Bool

    var body: some View {
        let displayWords = buildDisplayWords()

        ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 0) {
                    ForEach(Array(displayWords.enumerated()), id: \.offset) { index, wordInfo in
                        // Dashed lines around input box, not the target
                        let useDotted = wordInfo.isInputBox

                        LadderRungView(
                            word: wordInfo.word,
                            isFirst: index == 0,
                            isLast: index == displayWords.count - 1,
                            isPlaceholder: wordInfo.isPlaceholder && !gaveUp,
                            isInputBox: wordInfo.isInputBox,
                            useDottedTop: useDotted,
                            useDottedBottom: useDotted
                        )
                        .id(index == displayWords.count - 1 ? "scrollEnd" : "word-\(index)")
                    }
                }
            }
            .onChange(of: wordChain.count) { _, _ in
                withAnimation(.easeOut(duration: 0.3)) {
                    proxy.scrollTo("scrollEnd", anchor: .bottom)
                }
            }
            .onAppear {
                // Scroll to show the target word (end of ladder) on initial display
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    proxy.scrollTo("scrollEnd", anchor: .bottom)
                }
            }
        }
    }

    private func buildDisplayWords() -> [WordInfo] {
        var words: [WordInfo] = []

        // If gave up, show the chain as-is
        if gaveUp {
            for word in wordChain {
                let isTargetWord = word.lowercased() == targetWord.lowercased()
                words.append(WordInfo(word: word, isTarget: isTargetWord, isPlaceholder: false))
            }
            return words
        }

        // If game complete (won), show the complete chain
        if isComplete {
            for word in wordChain {
                let isTargetWord = word.lowercased() == targetWord.lowercased()
                words.append(WordInfo(word: word, isTarget: isTargetWord, isPlaceholder: false))
            }
            return words
        }

        // Game in progress: wordChain contains [start, ...guesses..., target]
        // Show all except target, then input box, then target as placeholder
        let wordsWithoutTarget = wordChain.dropLast()
        for word in wordsWithoutTarget {
            words.append(WordInfo(word: word, isTarget: false, isPlaceholder: false))
        }

        // Add blank input box to show where user is typing
        words.append(WordInfo(word: "", isTarget: false, isPlaceholder: false, isInputBox: true))

        // Add target word as placeholder
        words.append(WordInfo(word: targetWord, isTarget: true, isPlaceholder: true))

        return words
    }
}

struct WordInfo {
    let word: String
    let isTarget: Bool
    let isPlaceholder: Bool
    let isInputBox: Bool

    init(word: String, isTarget: Bool, isPlaceholder: Bool, isInputBox: Bool = false) {
        self.word = word
        self.isTarget = isTarget
        self.isPlaceholder = isPlaceholder
        self.isInputBox = isInputBox
    }
}

// MARK: - Ladder Rung View

struct LadderRungView: View {
    let word: String
    let isFirst: Bool
    let isLast: Bool
    let isPlaceholder: Bool
    let isInputBox: Bool
    let useDottedTop: Bool
    let useDottedBottom: Bool

    private let fontSize: CGFloat = 32

    var body: some View {
        HStack(spacing: 0) {
            Rectangle()
                .fill(WordGolfColors.ladder)
                .frame(width: 4)

            VStack(spacing: 0) {
                if !isFirst {
                    if useDottedTop {
                        DottedLine()
                            .stroke(style: StrokeStyle(lineWidth: 3, dash: [6, 4]))
                            .foregroundColor(WordGolfColors.ladder)
                            .frame(height: 3)
                    } else {
                        Rectangle()
                            .fill(WordGolfColors.ladder)
                            .frame(height: 3)
                    }
                }

                if isInputBox {
                    // Blank white input box
                    Rectangle()
                        .fill(Color.white.opacity(0.8))
                        .frame(maxWidth: .infinity)
                        .frame(height: fontSize + 32)
                } else {
                    Text(word)
                        .font(.custom("American Typewriter", size: fontSize).weight(.medium))
                        .foregroundColor(isPlaceholder ? WordGolfColors.ladder.opacity(0.7) : WordGolfColors.typewriterBrown)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.white.opacity(isPlaceholder ? 0.5 : 0.8))
                }

                if isLast {
                    if useDottedBottom {
                        DottedLine()
                            .stroke(style: StrokeStyle(lineWidth: 3, dash: [6, 4]))
                            .foregroundColor(WordGolfColors.ladder)
                            .frame(height: 3)
                    } else {
                        Rectangle()
                            .fill(WordGolfColors.ladder)
                            .frame(height: 3)
                    }
                }
            }

            Rectangle()
                .fill(WordGolfColors.ladder)
                .frame(width: 4)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Dotted Line Shape

struct DottedLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.width, y: rect.midY))
        return path
    }
}

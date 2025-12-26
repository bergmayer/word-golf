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

        VStack(spacing: 0) {
            ForEach(Array(displayWords.enumerated()), id: \.offset) { index, wordInfo in
                let showDottedTop = wordInfo.isTarget && !isComplete && !gaveUp

                LadderRungView(
                    word: wordInfo.word,
                    isFirst: index == 0,
                    isLast: index == displayWords.count - 1,
                    isPlaceholder: wordInfo.isPlaceholder && !gaveUp,
                    useDottedTop: showDottedTop,
                    useDottedBottom: wordInfo.isPlaceholder && !gaveUp
                )
            }
        }
    }

    private func buildDisplayWords() -> [WordInfo] {
        var words: [WordInfo] = []

        for word in wordChain {
            let isTargetWord = word.lowercased() == targetWord.lowercased()
            words.append(WordInfo(word: word, isTarget: isTargetWord, isPlaceholder: false))
        }

        let reachedTarget = wordChain.last?.lowercased() == targetWord.lowercased()
        if !reachedTarget && !isComplete && !gaveUp {
            words.append(WordInfo(word: targetWord, isTarget: true, isPlaceholder: true))
        }

        return words
    }
}

struct WordInfo {
    let word: String
    let isTarget: Bool
    let isPlaceholder: Bool
}

// MARK: - Ladder Rung View

struct LadderRungView: View {
    let word: String
    let isFirst: Bool
    let isLast: Bool
    let isPlaceholder: Bool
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

                Text(word)
                    .font(.custom("American Typewriter", size: fontSize).weight(.medium))
                    .foregroundColor(isPlaceholder ? WordGolfColors.ladder.opacity(0.7) : WordGolfColors.typewriterBrown)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Color.white.opacity(isPlaceholder ? 0.5 : 0.8))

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

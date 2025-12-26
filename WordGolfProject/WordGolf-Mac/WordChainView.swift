//
//  WordChainView.swift
//  WordGolf
//
//  Horizontal ladder-style word chain display for Mac
//
//  NOTE: This view displays puzzle words, which use "American Typewriter" font
//  to visually distinguish them from UI elements (which use "ChicagoFLF").
//

import SwiftUI
import WordGolfCore

struct WordChainView: View {
    let wordChain: [String]
    let targetWord: String
    let gameWon: Bool
    let gaveUp: Bool
    let optimalPath: [String]

    private let ladderColor = WordGolfColors.ladder
    private let typewriterBrown = WordGolfColors.typewriterBrown

    var body: some View {
        let displayWords = buildDisplayWords()

        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 0) {
                    // Left buffer
                    Spacer()
                        .frame(width: 20)

                VStack(spacing: 0) {
                    // Top rail
                    HStack(spacing: 0) {
                        ForEach(Array(displayWords.enumerated()), id: \.offset) { index, wordInfo in
                            if index > 0 {
                                // Rail connector - dashed before input box
                                let showDashedRail = wordInfo.isInputBox

                                if showDashedRail {
                                    DottedRail()
                                        .frame(width: 40, height: 4)
                                } else {
                                    Rectangle()
                                        .fill(ladderColor)
                                        .frame(width: 40, height: 4)
                                }
                            }

                            // Word segment top - dashed for input box
                            if wordInfo.isInputBox {
                                DottedRail()
                                    .frame(width: wordWidth(for: "????"), height: 4)
                            } else {
                                Rectangle()
                                    .fill(ladderColor)
                                    .frame(width: wordWidth(for: wordInfo.word), height: 4)
                            }
                        }
                    }

                    // Words row with arrows
                    HStack(spacing: 0) {
                        ForEach(Array(displayWords.enumerated()), id: \.offset) { index, wordInfo in
                            if index > 0 {
                                // Arrow between words - dashed before input box
                                let showDashedArrow = wordInfo.isInputBox

                                if showDashedArrow {
                                    // Dashed arrow before input box
                                    Text("⇢")
                                        .font(.custom("ChicagoFLF", size: 24))
                                        .foregroundColor(ladderColor.opacity(0.5))
                                        .frame(width: 40, height: 50)
                                } else {
                                    // Arrow (UI element uses ChicagoFLF)
                                    Text("→")
                                        .font(.custom("ChicagoFLF", size: 24))
                                        .foregroundColor(ladderColor)
                                        .frame(width: 40, height: 50)
                                }
                            }

                            // Word box
                            if wordInfo.isInputBox {
                                // Blank white input box (user's current input position)
                                Rectangle()
                                    .fill(Color.white)
                                    .frame(width: wordWidth(for: "????"), height: 50)
                                    .id("inputBox")
                            } else if wordInfo.isPlaceholder {
                                // Target word placeholder (faded)
                                Text(wordInfo.word)
                                    .font(.custom("American Typewriter", size: 26).weight(.medium))
                                    .foregroundColor(ladderColor)
                                    .frame(width: wordWidth(for: wordInfo.word), height: 50)
                                    .background(Color.white.opacity(0.4))
                            } else {
                                // Regular word
                                Text(wordInfo.word)
                                    .font(.custom("American Typewriter", size: 26).weight(.medium))
                                    .foregroundColor(typewriterBrown)
                                    .frame(width: wordWidth(for: wordInfo.word), height: 50)
                                    .background(Color.white.opacity(0.85))
                            }
                        }
                    }

                    // Bottom rail
                    HStack(spacing: 0) {
                        ForEach(Array(displayWords.enumerated()), id: \.offset) { index, wordInfo in
                            if index > 0 {
                                // Rail connector - dashed before input box
                                let showDashedRail = wordInfo.isInputBox

                                if showDashedRail {
                                    DottedRail()
                                        .frame(width: 40, height: 4)
                                } else {
                                    Rectangle()
                                        .fill(ladderColor)
                                        .frame(width: 40, height: 4)
                                }
                            }

                            // Word segment bottom - dashed for input box
                            if wordInfo.isInputBox {
                                DottedRail()
                                    .frame(width: wordWidth(for: "????"), height: 4)
                            } else {
                                Rectangle()
                                    .fill(ladderColor)
                                    .frame(width: wordWidth(for: wordInfo.word), height: 4)
                            }
                        }
                    }
                }

                    // Right buffer
                    Spacer()
                        .frame(width: 20)
                        .id("scrollEnd")
                }
            }
            .clipped()
            .onChange(of: wordChain.count) { _, _ in
                withAnimation(.easeOut(duration: 0.3)) {
                    proxy.scrollTo("scrollEnd", anchor: .trailing)
                }
            }
            .onAppear {
                // Scroll to end on initial display
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    proxy.scrollTo("scrollEnd", anchor: .trailing)
                }
            }
        }
    }

    private func wordWidth(for word: String) -> CGFloat {
        return CGFloat(max(word.count * 22, 90))
    }

    private func buildDisplayWords() -> [WordInfo] {
        var words: [WordInfo] = []

        // If gave up, show optimal path as-is
        if gaveUp {
            for word in optimalPath {
                let isTargetWord = word.lowercased() == targetWord.lowercased()
                words.append(WordInfo(word: word, isTarget: isTargetWord, isPlaceholder: false))
            }
            return words
        }

        // If game won, show the complete chain
        if gameWon {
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
        words.append(WordInfo(word: "????", isTarget: false, isPlaceholder: false, isInputBox: true))

        // Add target word as placeholder
        words.append(WordInfo(word: targetWord, isTarget: true, isPlaceholder: true))

        return words
    }
}

struct WordInfo: Identifiable {
    let id = UUID()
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

// Dotted rail for incomplete connections
struct DottedRail: View {
    private let ladderColor = Color(nsColor: NSColor(calibratedRed: 0.7, green: 0.45, blue: 0.2, alpha: 1.0))

    var body: some View {
        GeometryReader { geometry in
            Path { path in
                path.move(to: CGPoint(x: 0, y: geometry.size.height / 2))
                path.addLine(to: CGPoint(x: geometry.size.width, y: geometry.size.height / 2))
            }
            .stroke(style: StrokeStyle(lineWidth: 4, dash: [6, 4]))
            .foregroundColor(ladderColor)
        }
    }
}

#Preview {
    VStack(spacing: 40) {
        WordChainView(
            wordChain: ["head", "heal", "teal"],
            targetWord: "tail",
            gameWon: false,
            gaveUp: false,
            optimalPath: []
        )

        WordChainView(
            wordChain: ["head", "heal", "teal", "tell", "tall", "tail"],
            targetWord: "tail",
            gameWon: true,
            gaveUp: false,
            optimalPath: []
        )
    }
    .padding()
    .background(Color(nsColor: NSColor(calibratedRed: 0.95, green: 0.93, blue: 0.88, alpha: 1.0)))
}

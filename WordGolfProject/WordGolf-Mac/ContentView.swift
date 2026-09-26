//
//  ContentView.swift
//  WordGolf
//
//  Main game view following macOS Human Interface Guidelines
//
//  FONT USAGE:
//  - UI elements (logo, buttons, labels, help text) use "ChicagoFLF" font.
//    ChicagoFLF is a public domain recreation of the classic Macintosh Chicago
//    bitmap font, bundled with the app for consistent appearance on all platforms.
//  - Puzzle words (the actual game words, user input, word chain) use
//    "American Typewriter" to visually distinguish gameplay from UI chrome.
//

import SwiftUI
import WordGolfCore

struct ContentView: View {
    @EnvironmentObject var game: GameModel
    @FocusState private var isInputFocused: Bool
    private var hint1Revealed: String? { game.hintSlots[0] }
    private var hint2Revealed: String? { game.hintSlots[1] }
    @State private var showingExamplePopover = false

    private var inputBinding: Binding<String> {
        Binding(
            get: { game.currentInput },
            set: { value in
                game.currentInput = String(
                    value.lowercased()
                        .filter { KeyboardLogic.allLetters.contains($0) }
                        .prefix(4)
                )
            }
        )
    }

    var body: some View {
        ZStack {
            // Background image
            if let imagePath = Bundle.main.path(forResource: "index_card", ofType: "png"),
               let backgroundImage = NSImage(contentsOfFile: imagePath) {
                Image(nsImage: backgroundImage)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .ignoresSafeArea()
            }

            // Always show game content - puzzle is loaded instantly from cache
            gameContentView
        }
        .frame(minWidth: 900, minHeight: 502)
        .onChange(of: game.puzzleID) { _, _ in
            isInputFocused = game.canPlay
        }
    }

    private var gameContentView: some View {
        VStack(spacing: 0) {
                // Top zone: Header, challenge, input (fixed height)
                VStack(spacing: 12) {
                    // Header
                    headerView

                    // Challenge area (compact version)
                    compactChallengeView

                    // Win message or input section (fixed height to prevent layout shift)
                    ZStack {
                        if game.gameWon {
                            winMessage
                        } else if game.canPlay {
                            inputSection
                        }
                    }
                    .frame(height: 44, alignment: .center)
                }
                .padding(.top, 40)

                if game.gameWon {
                    GameResultView(game: game)
                        .padding(.horizontal, 40)
                        .padding(.vertical, 8)
                        .frame(maxHeight: .infinity)
                } else {
                    WordChainView(wordChain: game.wordChain, targetWord: game.targetWord,
                                  gameWon: false, gaveUp: false, optimalPath: game.optimalPath)
                        .padding(.horizontal, 40)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, maxHeight: 80)
                }

                Spacer(minLength: 0)

                // Status message (fixed position above buttons)
                if !game.statusMessage.isEmpty {
                    statusMessageView
                        .padding(.bottom, 8)
                }

                // Bottom zone: Fixed buttons with par/score in center
                HStack(alignment: .bottom) {
                    leftButtonsView

                    Spacer()

                    // Par/Score display (centered at bottom)
                    Group {
                        if game.gameWon {
                            if game.gaveUp {
                                Text("Solution (Par \(game.par))")
                                    .foregroundColor(.orange)
                            } else {
                                VStack(spacing: 2) {
                                    Text("\(game.scoreDescription) \u{2022} Score: \(game.lastScore)")
                                        .foregroundColor(Color(nsColor: NSColor(calibratedRed: 0.2, green: 0.6, blue: 0.3, alpha: 1.0)))
                                    Text("High Score: \(game.modeStatistics.highScore)")
                                        .font(.custom("ChicagoFLF", size: 12))
                                        .foregroundColor(typewriterLightBrown)
                                }
                            }
                        } else {
                            HStack(spacing: 12) {
                                Text("Par: \(game.par)")
                                    .foregroundColor(typewriterLightBrown)
                                Text("High Score: \(game.modeStatistics.highScore)")
                                    .foregroundColor(typewriterLightBrown)
                                if game.advancedMode {
                                    Text("ADV")
                                        .font(.custom("ChicagoFLF", size: 10))
                                        .foregroundColor(.orange)
                                        .padding(.horizontal, 4)
                                        .padding(.vertical, 2)
                                        .background(Color.orange.opacity(0.2))
                                        .cornerRadius(3)
                                }
                            }
                        }
                    }
                    .font(.custom("ChicagoFLF", size: 14))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 6)
                    .background(Color.white.opacity(0.85))
                    .cornerRadius(6)

                    Spacer()

                    rightButtonsView
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 12)
        }
    }

    // Use shared colors from WordGolfCore
    private let typewriterBrown = WordGolfColors.typewriterBrown
    private let typewriterLightBrown = WordGolfColors.typewriterLight
    private let ladderBrown = WordGolfColors.ladder

    // MARK: - Header View
    private var headerView: some View {
        Text("Word Golf")
            .font(.custom("ChicagoFLF", size: 48))
            .foregroundColor(ladderBrown)
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
            .background(Color.white.opacity(0.85))
            .cornerRadius(8)
    }

    // MARK: - Compact Challenge View (space-efficient)
    private var compactChallengeView: some View {
        HStack(spacing: 8) {
            // Current word box (wood-style like iOS)
            Text(game.currentWord)
                .font(.custom("American Typewriter", size: 20).bold())
                .foregroundColor(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(
                            LinearGradient(
                                colors: [
                                    WordGolfColors.woodGradientTop,
                                    WordGolfColors.woodGradientBottom
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(WordGolfColors.woodBorder, lineWidth: 2)
                )
                .shadow(color: .black.opacity(0.2), radius: 2, x: 1, y: 2)

            Text("\u{00BB}")
                .font(.custom("American Typewriter", size: 22).bold())
                .foregroundColor(ladderBrown)

            // Target word box (wood-style like iOS)
            Text(game.targetWord)
                .font(.custom("American Typewriter", size: 20).bold())
                .foregroundColor(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(
                            LinearGradient(
                                colors: [
                                    WordGolfColors.woodGradientTop,
                                    WordGolfColors.woodGradientBottom
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(WordGolfColors.woodBorder, lineWidth: 2)
                )
                .shadow(color: .black.opacity(0.2), radius: 2, x: 1, y: 2)
        }
    }

    // MARK: - Input Section
    private var inputSection: some View {
        HStack(spacing: 12) {
            TextField("Enter word", text: inputBinding)
                .textFieldStyle(.roundedBorder)
                .font(.custom("American Typewriter", size: 16))
                .focused($isInputFocused)
                .onSubmit {
                    if game.currentInput.count == 4 {
                        submitWord()
                    }
                }
                .frame(width: 400)

            Button(action: submitWord) {
                Text("\u{2192}")
                    .font(.custom("ChicagoFLF", size: 18))
                    .foregroundColor(.white)
                    .frame(width: 36, height: 36)
                    .background(typewriterBrown)
                    .cornerRadius(6)
            }
            .buttonStyle(.plain)
            .disabled(game.currentInput.count != 4)
            .help("Submit word")
        }
        .frame(height: 44)  // Fixed height to match ZStack container
        .padding(.horizontal, 40)
        .onAppear {
            isInputFocused = true
        }
    }

    // MARK: - Win Message View
    private var winMessage: some View {
        Text(game.gaveUp ? "Better luck next time!" : congratsMessage)
            .font(.custom("ChicagoFLF", size: 16))
            .foregroundColor(game.gaveUp ? typewriterBrown : .white)
            .padding(.horizontal, 16)
            .frame(height: 44)  // Fixed height to match inputSection
            .background(game.gaveUp ? Color.gray.opacity(0.3) : Color.green.opacity(0.85))
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(game.gaveUp ? Color.gray.opacity(0.5) : Color.green, lineWidth: 1)
            )
    }

    private var congratsMessage: String { game.congratulationsMessage }

    // MARK: - Status Message View
    private var statusMessageView: some View {
        Text(game.statusMessage)
            .font(.custom("ChicagoFLF", size: 13))
            .foregroundColor(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(Color.red.opacity(0.85))
            .cornerRadius(6)
    }

    // MARK: - Left Buttons View (fixed position)
    private var leftButtonsView: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !game.gameWon {
                // Combined Flip/Undo button - shows Flip at game start, Undo after moves
                if game.canFlip {
                    Button(action: {
                        game.flipDirection()
                        isInputFocused = true
                    }) {
                        Text("Flip")
                            .font(.custom("ChicagoFLF", size: 13))
                            .foregroundColor(typewriterBrown)
                            .frame(width: 70)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.plain)
                    .background(Color.white.opacity(0.9))
                    .cornerRadius(6)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(typewriterLightBrown, lineWidth: 1)
                    )
                    .help("Swap start and target words (\u{2318}F)")
                } else {
                    Button(action: {
                        game.undo()
                        isInputFocused = true
                    }) {
                        Text("Undo")
                            .font(.custom("ChicagoFLF", size: 13))
                            .foregroundColor(typewriterBrown)
                            .frame(width: 70)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.plain)
                    .background(Color.white.opacity(0.9))
                    .cornerRadius(6)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(typewriterLightBrown, lineWidth: 1)
                    )
                    .disabled(!game.canUndo)
                    .opacity(game.canUndo ? 1.0 : 0.5)
                    .help("Undo last word (\u{2318}\u{2325}Z)")
                }

                // Give Up button
                Button(action: {
                    game.giveUp()
                }) {
                    Text("Give Up")
                        .font(.custom("ChicagoFLF", size: 13))
                        .foregroundColor(typewriterBrown)
                        .frame(width: 70)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.plain)
                .background(Color.white.opacity(0.9))
                .cornerRadius(6)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(typewriterLightBrown, lineWidth: 1)
                )
                .help("Show the solution (\u{2318}\u{21E7}G)")
            } else {
                // New Game button when game is won
                Button(action: {
                    game.newChallenge()
                    isInputFocused = true
                }) {
                    Text("New Game")
                        .font(.custom("ChicagoFLF", size: 14))
                        .foregroundColor(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.plain)
                .background(typewriterBrown)
                .cornerRadius(6)
                .help("Start a new game (\u{2318}N)")
            }
        }
    }

    // MARK: - Right Buttons View (fixed position)
    private var rightButtonsView: some View {
        VStack(alignment: .center, spacing: 8) {
            // Help button (centered over hint buttons)
            Button(action: {
                showingExamplePopover.toggle()
            }) {
                Image(systemName: "questionmark.circle")
                    .font(.system(size: 18))
                    .foregroundColor(typewriterBrown)
                    .frame(width: 70, height: 24)
            }
            .buttonStyle(.plain)
            .popover(isPresented: $showingExamplePopover, arrowEdge: .leading) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("How to Play")
                        .font(.custom("ChicagoFLF", size: 14))
                    Text("Transform the Tee Word into the Hole Word by changing one letter at a time. Each swing must be a valid word.")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)

                    Text("Example")
                        .font(.custom("ChicagoFLF", size: 14))
                        .padding(.top, 4)
                    // Example puzzle words stay in American Typewriter
                    Text("HEAD \u{2192} HELD \u{2192} HELL \u{2192} TELL \u{2192} TALL \u{2192} TAIL")
                        .font(.custom("American Typewriter", size: 12))
                        .foregroundColor(.orange)

                    Text("Hints")
                        .font(.custom("ChicagoFLF", size: 14))
                        .padding(.top, 4)
                    Text("Hints reveal a next step from your current word toward the hole.")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                .padding(16)
                .frame(width: 320)
            }

            if !game.gameWon {
                // First hint button - revealed hints are puzzle words, use American Typewriter
                if let hint = hint1Revealed {
                    Text(hint.uppercased())
                        .font(.custom("American Typewriter", size: 14).bold())
                        .foregroundColor(Color(nsColor: NSColor(calibratedRed: 0.6, green: 0.35, blue: 0.1, alpha: 1.0)))
                        .frame(width: 70)
                        .padding(.vertical, 6)
                        .background(Color.white.opacity(0.9))
                        .cornerRadius(6)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(Color(nsColor: NSColor(calibratedRed: 0.6, green: 0.35, blue: 0.1, alpha: 0.5)), lineWidth: 1)
                        )
                } else {
                    Button(action: { revealHint(slot: 1) }) {
                        Text("Hint")
                            .font(.custom("ChicagoFLF", size: 13))
                            .foregroundColor(typewriterBrown)
                            .frame(width: 70)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.plain)
                    .background(Color.white.opacity(0.9))
                    .cornerRadius(6)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(typewriterLightBrown, lineWidth: 1)
                    )
                    .help("Reveal the next step from your current word (1 point)")
                    .accessibilityLabel("Next-step hint, 1 point")
                    .disabled(!canGetHint(slot: 1))
                    .opacity(canGetHint(slot: 1) ? 1.0 : 0.5)
                }

                // Second hint button - revealed hints are puzzle words, use American Typewriter
                if let hint = hint2Revealed {
                    Text(hint.uppercased())
                        .font(.custom("American Typewriter", size: 14).bold())
                        .foregroundColor(Color(nsColor: NSColor(calibratedRed: 0.6, green: 0.35, blue: 0.1, alpha: 1.0)))
                        .frame(width: 70)
                        .padding(.vertical, 6)
                        .background(Color.white.opacity(0.9))
                        .cornerRadius(6)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(Color(nsColor: NSColor(calibratedRed: 0.6, green: 0.35, blue: 0.1, alpha: 0.5)), lineWidth: 1)
                        )
                } else {
                    Button(action: { revealHint(slot: 2) }) {
                        Text("Hint")
                            .font(.custom("ChicagoFLF", size: 13))
                            .foregroundColor(typewriterBrown)
                            .frame(width: 70)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.plain)
                    .background(Color.white.opacity(0.9))
                    .cornerRadius(6)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(typewriterLightBrown, lineWidth: 1)
                    )
                    .help("Reveal the next step from your current word (1 point)")
                    .accessibilityLabel("Next-step hint, 1 point")
                    .disabled(!canGetHint(slot: 2))
                    .opacity(canGetHint(slot: 2) ? 1.0 : 0.5)
                }
            }
        }
    }

    private func canGetHint(slot: Int) -> Bool {
        let revealed = slot == 1 ? hint1Revealed : hint2Revealed
        return revealed == nil && game.canGetHint
    }

    private func revealHint(slot: Int) {
        game.getHint(slot: slot - 1)
    }


    // MARK: - Helper Methods
    private func submitWord() {
        game.submitWord(game.currentInput)
        isInputFocused = true
    }

}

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
    @Environment(\.openWindow) private var openWindow
    @State private var hint1Revealed: String? = nil
    @State private var hint2Revealed: String? = nil
    @State private var showingExamplePopover = false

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
        .onReceive(NotificationCenter.default.publisher(for: .newGame)) { _ in
            game.newChallenge()
            resetHints()
            isInputFocused = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .undoWord)) { _ in
            game.undo()
            isInputFocused = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .flipDirection)) { _ in
            game.flipDirection()
            isInputFocused = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .getHint)) { _ in
            openWindow(id: "hint")
        }
        .onReceive(NotificationCenter.default.publisher(for: .giveUp)) { _ in
            game.giveUp()
        }
        .onReceive(NotificationCenter.default.publisher(for: .setDifficulty)) { notification in
            if let difficulty = notification.object as? DifficultyLevel {
                game.setDifficulty(difficulty)
                isInputFocused = true
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .toggleAdvancedMode)) { _ in
            game.setAdvancedMode(!game.advancedMode)
            resetHints()
            isInputFocused = true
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

                    // Win message or input section
                    if game.gameWon {
                        winMessage
                    } else {
                        inputSection
                    }
                }
                .padding(.top, 40)

                // Middle zone: Word chain in scrollable area with fixed max height
                ScrollView(.horizontal, showsIndicators: false) {
                    WordChainView(
                        wordChain: game.wordChain,
                        targetWord: game.targetWord,
                        gameWon: game.gameWon,
                        gaveUp: game.gaveUp,
                        optimalPath: game.optimalPath
                    )
                    .padding(.horizontal, 40)
                    .padding(.vertical, 8)
                }
                .frame(maxWidth: .infinity, maxHeight: 80)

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
                                    Text("High Score: \(game.highScore)")
                                        .font(.custom("ChicagoFLF", size: 12))
                                        .foregroundColor(typewriterLightBrown)
                                }
                            }
                        } else {
                            HStack(spacing: 12) {
                                Text("Par: \(game.par)")
                                    .foregroundColor(typewriterLightBrown)
                                Text("High Score: \(game.highScore)")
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

    // Typewriter brown color used throughout
    private let typewriterBrown = Color(nsColor: NSColor(calibratedRed: 0.25, green: 0.2, blue: 0.15, alpha: 1.0))
    private let typewriterLightBrown = Color(nsColor: NSColor(calibratedRed: 0.4, green: 0.35, blue: 0.3, alpha: 1.0))
    private let ladderBrown = Color(nsColor: NSColor(calibratedRed: 0.7, green: 0.45, blue: 0.2, alpha: 1.0))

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
                                    Color(nsColor: NSColor(calibratedRed: 0.6, green: 0.45, blue: 0.3, alpha: 1.0)),
                                    Color(nsColor: NSColor(calibratedRed: 0.5, green: 0.35, blue: 0.2, alpha: 1.0))
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color(nsColor: NSColor(calibratedRed: 0.45, green: 0.3, blue: 0.15, alpha: 1.0)), lineWidth: 2)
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
                                    Color(nsColor: NSColor(calibratedRed: 0.6, green: 0.45, blue: 0.3, alpha: 1.0)),
                                    Color(nsColor: NSColor(calibratedRed: 0.5, green: 0.35, blue: 0.2, alpha: 1.0))
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color(nsColor: NSColor(calibratedRed: 0.45, green: 0.3, blue: 0.15, alpha: 1.0)), lineWidth: 2)
                )
                .shadow(color: .black.opacity(0.2), radius: 2, x: 1, y: 2)
        }
    }

    // MARK: - Input Section
    private var inputSection: some View {
        HStack(spacing: 12) {
            TextField("Enter word", text: $game.currentInput)
                .textFieldStyle(.roundedBorder)
                .font(.custom("American Typewriter", size: 16))
                .focused($isInputFocused)
                .onSubmit {
                    submitWord()
                }
                .frame(width: 400, height: 36)
                .background(Color.white.opacity(0.9))
                .cornerRadius(6)
                .onChange(of: game.currentInput) { oldValue, newValue in
                    // Limit to 4 characters and lowercase
                    if newValue.count > 4 {
                        game.currentInput = String(newValue.prefix(4))
                    }
                    game.currentInput = game.currentInput.lowercased()
                }

            Button(action: submitWord) {
                Text("\u{2192}")
                    .font(.custom("ChicagoFLF", size: 18))
                    .foregroundColor(.white)
                    .frame(width: 36, height: 36)
                    .background(typewriterBrown)
                    .cornerRadius(6)
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.return, modifiers: [])
            .help("Submit word")
        }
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
            .padding(.vertical, 10)
            .background(game.gaveUp ? Color.gray.opacity(0.3) : Color.green.opacity(0.85))
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(game.gaveUp ? Color.gray.opacity(0.5) : Color.green, lineWidth: 1)
            )
    }

    private var congratsMessage: String {
        let effectiveSwings = game.userSwings + game.hintsUsed
        let diff = game.par - effectiveSwings
        if diff > 2 {
            return "Albatross! Incredible!"
        } else if diff == 2 {
            return "Eagle! Amazing!"
        } else if diff == 1 {
            return "Birdie! Nice work!"
        } else if diff == 0 {
            return "Par! Well done!"
        } else if diff == -1 {
            return "Bogey. Good effort!"
        } else if diff == -2 {
            return "Double Bogey"
        } else {
            return "Solved!"
        }
    }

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
                    .help("Undo last word (\u{2318}Z)")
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
                    resetHints()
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
                .keyboardShortcut("n", modifiers: .command)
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
                        .font(.custom("ChicagoFLF", size: 12))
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
                    Text("Hints reveal words from the shortest solution path\u{2014}not necessarily the next word in sequence.")
                        .font(.custom("ChicagoFLF", size: 12))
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
        game.getHint()
        if let hint = game.hints.last {
            if slot == 1 {
                hint1Revealed = hint
            } else {
                hint2Revealed = hint
            }
        }
    }

    private func resetHints() {
        hint1Revealed = nil
        hint2Revealed = nil
    }

    // MARK: - Helper Methods
    private func submitWord() {
        game.submitWord(game.currentInput)
        isInputFocused = true
    }

}

// #Preview {
//     ContentView()
//         .frame(width: 700, height: 600)
// }

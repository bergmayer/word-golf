//
//  ContentView_iOS.swift
//  WordGolf-iOS
//
//  Main game view for iOS
//
//  FONT USAGE:
//  - UI elements use "ChicagoFLF" (public domain recreation of classic Mac Chicago font)
//  - Puzzle words use "American Typewriter" to distinguish gameplay from UI

import SwiftUI
import WordGolfCore

// MARK: - Main Content View

struct ContentView_iOS: View {
    @EnvironmentObject var game: GameModel
    // Note: HardwareKeyboardObserver removed - it was interfering with TextField in sheets
    @State private var hint1Revealed: String? = nil
    @State private var hint2Revealed: String? = nil
    @State private var showingAbout = false
    @State private var showingHelp = false
    @State private var showingSolver = false
    @State private var showingHelpPopover = false
    @FocusState private var isInputFocused: Bool

    private var isIPad: Bool {
        UIDevice.current.userInterfaceIdiom == .pad
    }

    // Use custom keyboard on both iPhone and iPad
    private var useCustomKeyboard: Bool {
        true
    }

    private var showKeyboard: Bool {
        !game.gameWon && !game.gaveUp
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .bottom) {
                // Background layer - index card image
                IndexCardBackground()

                // Main game content
                VStack(spacing: 0) {
                    gameContent

                    // Reserve space for keyboard when shown
                    if showKeyboard && useCustomKeyboard {
                        Color.clear.frame(height: isIPad ? 300 : 280)
                    }
                }

                // Custom keyboard overlay at bottom
                if useCustomKeyboard {
                    VStack(spacing: 0) {
                        Spacer()

                        if showKeyboard {
                            SmartKeyboardView(
                                currentInput: $game.currentInput,
                                sourceWord: game.sourceWordForInput,
                                onSubmit: {
                                    game.submitWord(game.currentInput)
                                }
                            )
                            .transition(.move(edge: .bottom))
                        }
                    }
                    .animation(.easeOut(duration: 0.25), value: showKeyboard)
                }
            }
        }
        .ignoresSafeArea(.container, edges: .bottom)
        .sheet(isPresented: $showingAbout) {
            AboutView_iOS()
        }
        .sheet(isPresented: $showingHelp) {
            HelpView()
        }
        .sheet(isPresented: $showingSolver) {
            SolverView_iOS()
                .environmentObject(game)
        }
    }

    // MARK: - Game Content

    private var gameContent: some View {
        VStack(spacing: 0) {
            // Top section with controls
            VStack(spacing: 16) {
                headerRow
                hintButtonsRow
                challengeView

                if !game.gameWon {
                    inputSection
                }
            }
            .padding(.top, 8)
            .padding(.horizontal, 16)

            // Word chain area
            wordChainSection
                .frame(maxHeight: .infinity)
        }
    }

    // MARK: - Header Row

    private var headerRow: some View {
        ZStack {
            Text("Word Golf")
                .font(.custom("ChicagoFLF", size: 32))
                .foregroundColor(WordGolfColors.ladder)
                .padding(.horizontal, 16)
                .padding(.vertical, 6)
                .background(Color.white.opacity(0.85))
                .cornerRadius(8)

            HStack {
                gearMenu
                Spacer()
                helpButton
            }
        }
    }

    // MARK: - Help Button

    private var helpButton: some View {
        Button {
            showingHelpPopover.toggle()
        } label: {
            Image(systemName: "questionmark.circle")
                .font(.system(size: 26, weight: .medium))
                .foregroundColor(WordGolfColors.typewriterBrown)
                .frame(width: 44, height: 44)
        }
        .popover(isPresented: $showingHelpPopover) {
            QuickHelpPopover()
        }
    }

    // MARK: - Gear Menu

    private var gearMenu: some View {
        Menu {
            Menu("Difficulty") {
                ForEach(DifficultyLevel.allCases) { level in
                    Button {
                        game.setDifficulty(level)
                        resetHints()
                    } label: {
                        HStack {
                            Text(level.displayName)
                            if game.difficulty == level {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
            }

            Toggle(isOn: Binding(
                get: { game.advancedMode },
                set: { game.setAdvancedMode($0); resetHints() }
            )) {
                Label("Advanced Mode", systemImage: "star.fill")
            }

            Divider()

            Button {
                game.newChallenge()
                resetHints()
            } label: {
                Label("New Game", systemImage: "plus.circle")
            }

            Button {
                game.flipDirection()
            } label: {
                Label("Flip Direction", systemImage: "arrow.left.arrow.right")
            }
            .disabled(!game.canFlip)

            Button {
                game.giveUp()
                showingSolver = true
            } label: {
                Label("Solver (ends game)", systemImage: "wand.and.stars")
            }

            Divider()

            Button(role: .destructive) {
                game.giveUp()
            } label: {
                Label("Give Up", systemImage: "flag")
            }
            .disabled(game.gameWon)

            Divider()

            Button {
                showingHelp = true
            } label: {
                Label("How to Play", systemImage: "questionmark.circle")
            }

            Button {
                showingAbout = true
            } label: {
                Label("About Word Golf", systemImage: "info.circle")
            }
        } label: {
            Image(systemName: "gearshape.fill")
                .font(.system(size: 24))
                .foregroundColor(WordGolfColors.typewriterBrown)
                .frame(width: 44, height: 44)
        }
    }

    // MARK: - Hint Buttons Row

    private var hintButtonsRow: some View {
        HStack(spacing: 12) {
            if game.gameWon {
                // Show congratulations message when puzzle is solved
                winMessage
            } else {
                HintButton(revealed: hint1Revealed) {
                    game.getHint()
                    if let hint = game.hints.last {
                        hint1Revealed = hint
                    }
                }
                .disabled(!game.canGetHint)

                HintButton(revealed: hint2Revealed) {
                    game.getHint()
                    if let hint = game.hints.last {
                        hint2Revealed = hint
                    }
                }
                .disabled(!game.canGetHint)
            }

            Spacer()

            if !game.gameWon {
                flipUndoButton
                giveUpButton
            } else {
                newGameButton
            }
        }
    }

    private var winMessage: some View {
        Text(game.gaveUp ? "Better luck next time!" : congratsMessage)
            .font(.custom("ChicagoFLF", size: 14))
            .foregroundColor(game.gaveUp ? WordGolfColors.typewriterBrown : .white)
            .padding(.horizontal, 12)
            .frame(height: 40)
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

    private var flipUndoButton: some View {
        Group {
            if game.canFlip {
                Button {
                    game.flipDirection()
                } label: {
                    Image(systemName: "arrow.left.arrow.right")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundColor(WordGolfColors.typewriterBrown)
                        .frame(width: 40, height: 40)
                        .background(Color.white.opacity(0.9))
                        .cornerRadius(8)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(WordGolfColors.typewriterLight.opacity(0.5), lineWidth: 1)
                        )
                }
            } else {
                Button {
                    game.undo()
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundColor(WordGolfColors.typewriterBrown)
                        .frame(width: 40, height: 40)
                        .background(Color.white.opacity(0.9))
                        .cornerRadius(8)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(WordGolfColors.typewriterLight.opacity(0.5), lineWidth: 1)
                        )
                }
                .disabled(!game.canUndo)
                .opacity(game.canUndo ? 1.0 : 0.4)
            }
        }
    }

    private var giveUpButton: some View {
        Button {
            game.giveUp()
        } label: {
            Text("Give Up")
                .font(.custom("ChicagoFLF", size: 16))
                .foregroundColor(Color(red: 0.6, green: 0.2, blue: 0.2))
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.white.opacity(0.9))
                .overlay(
                    Rectangle()
                        .stroke(Color(red: 0.6, green: 0.2, blue: 0.2), style: StrokeStyle(lineWidth: 2, dash: [4, 2]))
                        .padding(2)
                )
        }
    }

    private var newGameButton: some View {
        Button {
            game.newChallenge()
            resetHints()
        } label: {
            Text("New Game")
                .font(.custom("ChicagoFLF", size: 16))
                .foregroundColor(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(WordGolfColors.typewriterBrown)
                .cornerRadius(6)
        }
    }

    // MARK: - Challenge View

    private var challengeView: some View {
        HStack(spacing: 12) {
            WoodWordBox(word: game.currentWord)

            Text("\u{00BB}")
                .font(.custom("American Typewriter", size: 24).bold())
                .foregroundColor(WordGolfColors.wood)

            WoodWordBox(word: game.targetWord)
        }
    }

    // MARK: - Input Section

    @ViewBuilder
    private var inputSection: some View {
        if useCustomKeyboard {
            inputDisplay
        } else {
            // iPad with hardware keyboard - use system keyboard input
            iPadInputSection
        }
    }

    private var iPadInputSection: some View {
        HStack(spacing: 12) {
            TextField("", text: $game.currentInput)
                .font(.custom("American Typewriter", size: 28))
                .foregroundColor(WordGolfColors.typewriterBrown)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .multilineTextAlignment(.center)
                .frame(width: 150, height: 50)
                .background(Color.white.opacity(0.95))
                .cornerRadius(8)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(WordGolfColors.typewriterBrown.opacity(0.5), lineWidth: 2)
                )
                .focused($isInputFocused)
                .onChange(of: game.currentInput) { _, newValue in
                    game.currentInput = String(newValue.prefix(4)).lowercased()
                }
                .onSubmit {
                    if game.currentInput.count == 4 {
                        game.submitWord(game.currentInput)
                    }
                }

            Button {
                if game.currentInput.count == 4 {
                    game.submitWord(game.currentInput)
                }
            } label: {
                Text("Submit")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(game.currentInput.count == 4 ? Color.blue : Color.blue.opacity(0.3))
                    )
            }
            .disabled(game.currentInput.count != 4)
        }
        .padding(.horizontal, 24)
        .onAppear {
            isInputFocused = true
        }
    }

    private var inputDisplay: some View {
        HStack(spacing: 8) {
            ForEach(0..<4, id: \.self) { index in
                letterBox(at: index)
            }
        }
        .padding(.horizontal, 24)
    }

    private func letterBox(at index: Int) -> some View {
        let inputArray = Array(game.currentInput)
        let letter = index < inputArray.count ? String(inputArray[index]).uppercased() : ""

        return Text(letter)
            .font(.custom("American Typewriter", size: 28))
            .foregroundColor(WordGolfColors.typewriterBrown)
            .frame(width: 50, height: 50)
            .background(Color.white.opacity(0.95))
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(
                        index < game.currentInput.count
                            ? WordGolfColors.typewriterBrown.opacity(0.5)
                            : WordGolfColors.typewriterLight.opacity(0.3),
                        lineWidth: 2
                    )
            )
    }

    // MARK: - Word Chain Section

    private var wordChainSection: some View {
        VStack(spacing: 12) {
            parStatusBanner

            // NOTE: WordLadderView has its own internal ScrollView with ScrollViewReader
            // for auto-scrolling to the input box. DO NOT wrap this in another ScrollView
            // or the auto-scroll will break.
            WordLadderView(
                wordChain: game.gaveUp ? game.optimalPath : game.wordChain,
                targetWord: game.targetWord,
                isComplete: game.gameWon,
                gaveUp: game.gaveUp
            )
            .padding(.horizontal, 40)
            .padding(.bottom, 20)
        }
        .padding(.top, 12)
    }

    // MARK: - Par/Status Banner

    private var parStatusBanner: some View {
        HStack {
            Spacer()
            Group {
                if game.gameWon {
                    if game.gaveUp {
                        Text("Solution (Par \(game.par))")
                            .foregroundColor(.orange)
                    } else {
                        VStack(spacing: 2) {
                            Text("\(game.scoreDescription) \u{2022} Score: \(game.lastScore)")
                                .foregroundColor(Color(red: 0.2, green: 0.6, blue: 0.3))
                            Text("High Score: \(game.highScore)")
                                .font(.custom("ChicagoFLF", size: 14))
                                .foregroundColor(WordGolfColors.typewriterLight)
                        }
                    }
                } else if !game.statusMessage.isEmpty {
                    Text(game.statusMessage)
                        .foregroundColor(.red)
                } else {
                    HStack(spacing: 16) {
                        Text("Par: \(game.par)")
                            .foregroundColor(WordGolfColors.typewriterLight)
                        Text("High Score: \(game.highScore)")
                            .foregroundColor(WordGolfColors.typewriterLight)
                        if game.advancedMode {
                            Text("ADV")
                                .font(.custom("ChicagoFLF", size: 12))
                                .foregroundColor(.orange)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.orange.opacity(0.2))
                                .cornerRadius(4)
                        }
                    }
                }
            }
            .font(.custom("ChicagoFLF", size: 18))
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(Color.white.opacity(0.9))
            .cornerRadius(8)
            Spacer()
        }
    }

    private func resetHints() {
        hint1Revealed = nil
        hint2Revealed = nil
    }
}

// MARK: - Preview

#Preview {
    ContentView_iOS()
        .environmentObject(GameModel())
}

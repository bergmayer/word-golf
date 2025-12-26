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
    @StateObject private var keyboardObserver = HardwareKeyboardObserver()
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

    private var useCustomKeyboard: Bool {
        // Use custom keyboard on iPhone always, or iPad without hardware keyboard
        #if targetEnvironment(simulator)
        // In simulator, always use custom keyboard (Mac keyboard is detected as hardware)
        return true
        #else
        return !isIPad || !keyboardObserver.isHardwareKeyboardConnected
        #endif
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
        .alert("About Word Golf", isPresented: $showingAbout) {
            Button("OK", role: .cancel) { }
        } message: {
            Text("Transform one word into another by changing one letter at a time.\n\nVersion 1.0\nCopyright 2025 John Bergmayer\nLicensed under GPL 3.0\n\nhttps://github.com/bergmayer/word-golf")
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
                .foregroundColor(Colors.ladder)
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
                .foregroundColor(Colors.typewriterBrown)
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
                .foregroundColor(Colors.typewriterBrown)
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
            .foregroundColor(game.gaveUp ? Colors.typewriterBrown : .white)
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
                        .foregroundColor(Colors.typewriterBrown)
                        .frame(width: 40, height: 40)
                        .background(Color.white.opacity(0.9))
                        .cornerRadius(8)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(Colors.typewriterLight.opacity(0.5), lineWidth: 1)
                        )
                }
            } else {
                Button {
                    game.undo()
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundColor(Colors.typewriterBrown)
                        .frame(width: 40, height: 40)
                        .background(Color.white.opacity(0.9))
                        .cornerRadius(8)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(Colors.typewriterLight.opacity(0.5), lineWidth: 1)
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
                .background(Colors.typewriterBrown)
                .cornerRadius(6)
        }
    }

    // MARK: - Challenge View

    private var challengeView: some View {
        HStack(spacing: 12) {
            WoodWordBox(word: game.currentWord)

            Text("\u{00BB}")
                .font(.custom("American Typewriter", size: 24).bold())
                .foregroundColor(Colors.wood)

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
                .foregroundColor(Colors.typewriterBrown)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .multilineTextAlignment(.center)
                .frame(width: 150, height: 50)
                .background(Color.white.opacity(0.95))
                .cornerRadius(8)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Colors.typewriterBrown.opacity(0.5), lineWidth: 2)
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
            .foregroundColor(Colors.typewriterBrown)
            .frame(width: 50, height: 50)
            .background(Color.white.opacity(0.95))
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(
                        index < game.currentInput.count
                            ? Colors.typewriterBrown.opacity(0.5)
                            : Colors.typewriterLight.opacity(0.3),
                        lineWidth: 2
                    )
            )
    }

    // MARK: - Word Chain Section

    private var wordChainSection: some View {
        VStack(spacing: 12) {
            parStatusBanner

            ScrollView {
                WordLadderView(
                    wordChain: game.gaveUp ? game.optimalPath : game.wordChain,
                    targetWord: game.targetWord,
                    isComplete: game.gameWon,
                    gaveUp: game.gaveUp
                )
                .padding(.horizontal, 40)
                .padding(.bottom, 20)
            }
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
                                .foregroundColor(Colors.typewriterLight)
                        }
                    }
                } else if !game.statusMessage.isEmpty {
                    Text(game.statusMessage)
                        .foregroundColor(.red)
                } else {
                    HStack(spacing: 16) {
                        Text("Par: \(game.par)")
                            .foregroundColor(Colors.typewriterLight)
                        Text("High Score: \(game.highScore)")
                            .foregroundColor(Colors.typewriterLight)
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

// MARK: - Colors

private enum Colors {
    static let typewriterBrown = Color(red: 0.25, green: 0.2, blue: 0.15)
    static let typewriterLight = Color(red: 0.4, green: 0.35, blue: 0.3)
    static let wood = Color(red: 0.55, green: 0.4, blue: 0.25)
    static let woodBorder = Color(red: 0.45, green: 0.3, blue: 0.15)
    static let ladder = Color(red: 0.7, green: 0.45, blue: 0.2)
    static let indexCard = Color(red: 0.95, green: 0.93, blue: 0.88)
}

// MARK: - Index Card Background

struct IndexCardBackground: View {
    var body: some View {
        GeometryReader { geometry in
            if let imagePath = Bundle.main.path(forResource: "index_card", ofType: "png"),
               let uiImage = UIImage(contentsOfFile: imagePath) {
                Image(uiImage: uiImage)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .rotationEffect(.degrees(90))
                    .frame(width: geometry.size.height * 1.2, height: geometry.size.width * 1.2)
                    .position(x: geometry.size.width / 2, y: geometry.size.height / 2)
            } else {
                Colors.indexCard
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

// MARK: - Loading View

struct LoadingView: View {
    var body: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.5)
            Text("Loading...")
                .font(.custom("ChicagoFLF", size: 18))
                .foregroundColor(Colors.typewriterBrown)
        }
    }
}

// MARK: - Quick Help Popover

struct QuickHelpPopover: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("How to Play")
                .font(.custom("ChicagoFLF", size: 16))
            Text("Transform the Tee Word into the Hole Word by changing one letter at a time. Each swing must be a valid word.")
                .font(.custom("ChicagoFLF", size: 14))
                .foregroundColor(.secondary)

            Text("Example")
                .font(.custom("ChicagoFLF", size: 16))
                .padding(.top, 4)
            Text("HEAD \u{2192} HELD \u{2192} HELL \u{2192} TELL \u{2192} TALL \u{2192} TAIL")
                .font(.custom("American Typewriter", size: 14))
                .foregroundColor(.orange)

            Text("Hints")
                .font(.custom("ChicagoFLF", size: 16))
                .padding(.top, 4)
            Text("Hints reveal words from the shortest solution path\u{2014}not necessarily the next word in sequence.")
                .font(.custom("ChicagoFLF", size: 14))
                .foregroundColor(.secondary)
        }
        .padding(20)
        .frame(width: 320)
        .presentationCompactAdaptation(.popover)
    }
}

// MARK: - Hint Button

struct HintButton: View {
    let revealed: String?
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        if let hint = revealed {
            Text(hint.uppercased())
                .font(.custom("American Typewriter", size: 18).bold())
                .foregroundColor(.orange)
                .frame(width: 80, height: 40)
                .background(Color.white.opacity(0.9))
                .cornerRadius(8)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.orange.opacity(0.5), lineWidth: 1)
                )
        } else {
            Button(action: action) {
                Image(systemName: "lightbulb")
                    .font(.system(size: 24))
                    .foregroundColor(Colors.typewriterBrown)
                    .frame(width: 80, height: 40)
                    .background(Color.white.opacity(0.9))
                    .cornerRadius(8)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Colors.typewriterLight.opacity(0.5), lineWidth: 1)
                    )
            }
            .opacity(isEnabled ? 1.0 : 0.4)
        }
    }
}

// MARK: - Wood Word Box

struct WoodWordBox: View {
    let word: String

    var body: some View {
        Text(word)
            .font(.custom("American Typewriter", size: 22).bold())
            .foregroundColor(.white)
            .frame(minWidth: 70)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.6, green: 0.45, blue: 0.3),
                                Color(red: 0.5, green: 0.35, blue: 0.2)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(Colors.woodBorder, lineWidth: 2)
            )
            .shadow(color: .black.opacity(0.2), radius: 2, x: 1, y: 2)
    }
}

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
                .fill(Colors.ladder)
                .frame(width: 4)

            VStack(spacing: 0) {
                if !isFirst {
                    if useDottedTop {
                        DottedLine()
                            .stroke(style: StrokeStyle(lineWidth: 3, dash: [6, 4]))
                            .foregroundColor(Colors.ladder)
                            .frame(height: 3)
                    } else {
                        Rectangle()
                            .fill(Colors.ladder)
                            .frame(height: 3)
                    }
                }

                Text(word)
                    .font(.custom("American Typewriter", size: fontSize).weight(.medium))
                    .foregroundColor(isPlaceholder ? Colors.ladder.opacity(0.7) : Colors.typewriterBrown)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Color.white.opacity(isPlaceholder ? 0.5 : 0.8))

                if isLast {
                    if useDottedBottom {
                        DottedLine()
                            .stroke(style: StrokeStyle(lineWidth: 3, dash: [6, 4]))
                            .foregroundColor(Colors.ladder)
                            .frame(height: 3)
                    } else {
                        Rectangle()
                            .fill(Colors.ladder)
                            .frame(height: 3)
                    }
                }
            }

            Rectangle()
                .fill(Colors.ladder)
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

// MARK: - Help View

struct HelpView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    introSection
                    Divider()
                    scoringSection
                    Divider()
                    gameModesSection
                    Divider()
                    examplesSection
                    Divider()
                    historySection
                    Divider()
                    creditsSection
                }
                .padding(24)
            }
            .background(Colors.indexCard)
            .navigationTitle("How to Play")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private var introSection: some View {
        Group {
            Text("How to Play Word Golf")
                .font(.title2.bold())
                .foregroundColor(Colors.typewriterBrown)

            Text("Word Golf is a puzzle game where you transform a Tee Word (Start) into a Hole Word (End) by changing a single letter at a time. Each swing must form a playable word.")
                .font(.body)

            Text("The Objective")
                .font(.headline)
                .foregroundColor(Colors.typewriterBrown)
                .padding(.top, 8)

            Text("Your goal is to build a chain of words connecting the start and the end.")
                .font(.body)

            VStack(alignment: .leading, spacing: 8) {
                Text("1. Start: You are given a starting word and a target word.")
                Text("2. Swing: Change exactly one letter to form a new valid word.")
                Text("3. Hole Out: Continue until you reach the target word.")
            }
            .font(.body)
            .foregroundColor(.secondary)
        }
    }

    private var scoringSection: some View {
        Group {
            Text("Scoring")
                .font(.title3.bold())
                .foregroundColor(Colors.typewriterBrown)

            Text("Unlike real golf, where you want a low score, in Word Golf you want a high score. Your score is determined by the difficulty of the puzzle (the Par) and how efficiently you solve it.")
                .font(.body)

            Text("What is Par?")
                .font(.headline)
                .foregroundColor(Colors.typewriterBrown)
                .padding(.top, 8)

            Text("Every puzzle is generated using a list of common English words. The game calculates the shortest possible path between the two words. The length of this path is Par.")
                .font(.body)

            VStack(alignment: .leading, spacing: 6) {
                Text("Example: HEAD \u{2192} TAIL")
                    .font(.body)
                Text("HEAD \u{2192} HELD \u{2192} HELL \u{2192} TELL \u{2192} TALL \u{2192} TAIL")
                    .font(.custom("American Typewriter", size: 15))
                    .foregroundColor(.orange)
                Text("Par: 6 (The chain contains 6 words)")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            .padding(.vertical, 4)

            Text("Normal Mode Scoring")
                .font(.headline)
                .foregroundColor(Colors.typewriterBrown)

            Text("In Normal Mode, puzzles are generated using common words, but you can use any valid Scrabble word (including obscure ones) to find shortcuts.")
                .font(.body)

            VStack(alignment: .leading, spacing: 8) {
                Text("\u{2022} Match Par: You get points equal to the Par.")
                Text("\u{2022} Beat Par (Birdie/Eagle): +1 point for every word under Par.")
                Text("\u{2022} Over Par (Bogey): -1 point for every extra word (minimum: 1).")
            }
            .font(.body)
            .foregroundColor(.secondary)

            Text("Advanced Mode Scoring")
                .font(.headline)
                .foregroundColor(Colors.typewriterBrown)

            Text("In Advanced Mode, puzzles use the full word list. Since the game already calculated the shortest path using all available words, it is impossible to beat Par.")
                .font(.body)

            VStack(alignment: .leading, spacing: 8) {
                Text("\u{2022} Double Points: Solving the puzzle awards 2\u{00D7} Par.")
                Text("\u{2022} No Penalties: No point deductions for going over Par.")
            }
            .font(.body)
            .foregroundColor(.secondary)

            Text("Note: You lose 1 point for each Hint used in either mode.")
                .font(.subheadline)
                .italic()
                .foregroundColor(.secondary)
                .padding(.top, 4)

            Text("Difficulty Setting")
                .font(.headline)
                .foregroundColor(Colors.typewriterBrown)

            Text("The difficulty setting is a limit on how difficult a puzzle might be, but otherwise, the puzzles are generated randomly. It is possible for a puzzle in Unlimited Difficulty, in Advanced mode, to be easy to solve! But don't count on it.")
                .font(.body)
        }
    }

    private var gameModesSection: some View {
        Group {
            Text("Game Modes & Word Lists")
                .font(.title3.bold())
                .foregroundColor(Colors.typewriterBrown)

            Text("Normal Mode")
                .font(.headline)
                .foregroundColor(Colors.typewriterBrown)

            VStack(alignment: .leading, spacing: 6) {
                Text("\u{2022} The Puzzles: Created using a curated list of ~1,300 common 4-letter words.")
                Text("\u{2022} Your Dictionary: You can input words from a longer ~7,700 word list of valid 4-letter words.")
                Text("\u{2022} Strategy: Use your knowledge of obscure words to find shortcuts that the \"Common Word\" generator didn't see!")
            }
            .font(.body)
            .foregroundColor(.secondary)

            Text("Advanced Mode")
                .font(.headline)
                .foregroundColor(Colors.typewriterBrown)
                .padding(.top, 8)

            VStack(alignment: .leading, spacing: 6) {
                Text("\u{2022} The Puzzles: Created using the full word list (~7,700 words).")
                Text("\u{2022} Strategy: Survival. These puzzles can be tricky, and the connections might rely on very rare words.")
            }
            .font(.body)
            .foregroundColor(.secondary)
        }
    }

    private var examplesSection: some View {
        Group {
            Text("Examples")
                .font(.title3.bold())
                .foregroundColor(Colors.typewriterBrown)

            VStack(alignment: .leading, spacing: 6) {
                Text("Puzzle: HEAD \u{2192} TAIL (Par 6)")
                    .font(.body)

                Text("The \"Common\" Path (Par):")
                    .font(.subheadline)
                    .padding(.top, 4)
                Text("HEAD \u{2192} HELD \u{2192} HELL \u{2192} TELL \u{2192} TALL \u{2192} TAIL")
                    .font(.custom("American Typewriter", size: 14))
                    .foregroundColor(.orange)
                Text("Score: 6 Points")
                    .font(.subheadline)
                    .foregroundColor(.secondary)

                Text("The \"Shortcut\" Path (2 Under Par):")
                    .font(.subheadline)
                    .padding(.top, 8)
                Text("HEAD \u{2192} TEAD \u{2192} TEAL \u{2192} TAIL")
                    .font(.custom("American Typewriter", size: 14))
                    .foregroundColor(.orange)
                Text("Score: 8 Points (6 Base + 2 Bonus)")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }

            Text("The shorter solution depends on \"TEAD,\" which is an archaic but playable word for \"torch.\"")
                .font(.subheadline)
                .italic()
                .foregroundColor(.secondary)
                .padding(.top, 8)
        }
    }

    private var historySection: some View {
        Group {
            Text("History of the Game")
                .font(.title3.bold())
                .foregroundColor(Colors.typewriterBrown)

            Text("Pale Fire")
                .font(.headline)
                .foregroundColor(Colors.typewriterBrown)

            Text("The name \"Word Golf\" comes from Vladimir Nabokov's 1962 novel Pale Fire. The narrator, Charles Kinbote, describes the game as a pastime of the poet John Shade:")
                .font(.body)

            Text("\"Some of my records are: hate\u{2014}love in three, lass\u{2014}male in four, and live\u{2014}dead in five (with 'lend' in the middle).\"")
                .font(.subheadline)
                .italic()
                .foregroundColor(.secondary)
                .padding(.leading, 16)

            Text("Lewis Carroll's Doublets")
                .font(.headline)
                .foregroundColor(Colors.typewriterBrown)
                .padding(.top, 8)

            Text("While inspired by Nabokov, the puzzle itself was invented by Lewis Carroll (Charles Dodgson) on Christmas Day, 1877. Originally called \"Word-links,\" he devised it for Julia and Ethel Arnold.")
                .font(.body)

            Text("Carroll published the first puzzles under the name \"Doublets\" in Vanity Fair magazine in 1879. The game became a sensation in Victorian England and has appeared under many names since, including Laddergrams, Paragrams, and Stepword.")
                .font(.body)

            Text("For more on the history and mathematics of word ladders, visit Wikipedia.")
                .font(.body)
                .padding(.top, 8)
        }
    }

    private var creditsSection: some View {
        Group {
            Text("Credits & Acknowledgments")
                .font(.title3.bold())
                .foregroundColor(Colors.typewriterBrown)

            Text("Design Elements")
                .font(.headline)
                .foregroundColor(Colors.typewriterBrown)

            Text("The butterfly icon comes from Nabokov's invented species Vanessa incognita, which he sketched in a copy of Pale Fire inscribed to his wife Vera. Nabokov was a serious lepidopterist who discovered and named actual butterfly species during his lifetime.")
                .font(.body)

            Text("The index card background evokes the kind of ruled index cards Nabokov famously used to write his novels, composing scenes out of order and rearranging them as needed.")
                .font(.body)
                .padding(.top, 4)

            Text("Typography")
                .font(.headline)
                .foregroundColor(Colors.typewriterBrown)
                .padding(.top, 8)

            Text("The user interface uses [ChicagoFLF](https://fontlibrary.org/en/font/chicagoflf), a public domain recreation of the classic Macintosh Chicago bitmap font designed by Susan Kare. Puzzle words use American Typewriter.")
                .font(.body)
                .tint(.blue)
        }
    }
}

// MARK: - Solver View

struct SolverView_iOS: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var game: GameModel
    @StateObject private var solver = SolverModel_iOS()
    @State private var startWord: String = ""
    @State private var endWord: String = ""
    @State private var useAdvancedList: Bool = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                VStack(spacing: 8) {
                    Text("Word List")
                        .font(.custom("ChicagoFLF", size: 14))
                        .foregroundColor(Colors.typewriterLight)

                    Picker("", selection: $useAdvancedList) {
                        Text("Basic (~1,300)").tag(false)
                        Text("Advanced (~7,700)").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal)
                    .onChange(of: useAdvancedList) { _, newValue in
                        solver.loadDictionary(useAdvanced: newValue)
                    }
                }
                .padding(.top)

                HStack(spacing: 12) {
                    TextField("Start", text: $startWord)
                        .textFieldStyle(.roundedBorder)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .frame(width: 100)
                        .onChange(of: startWord) { _, newValue in
                            startWord = String(newValue.prefix(4)).lowercased()
                        }

                    Text("\u{2192}")
                        .font(.custom("ChicagoFLF", size: 20))
                        .foregroundColor(Colors.typewriterBrown)

                    TextField("End", text: $endWord)
                        .textFieldStyle(.roundedBorder)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .frame(width: 100)
                        .onChange(of: endWord) { _, newValue in
                            endWord = String(newValue.prefix(4)).lowercased()
                        }

                    Button("Solve") {
                        solver.findPath(from: startWord, to: endWord)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(startWord.count != 4 || endWord.count != 4 || solver.isSearching)
                }
                .padding(.horizontal)

                if solver.isSearching {
                    ProgressView("Searching...")
                        .padding()
                } else if let error = solver.errorMessage {
                    Text(error)
                        .font(.custom("ChicagoFLF", size: 14))
                        .foregroundColor(.red)
                        .padding()
                        .background(Color.red.opacity(0.1))
                        .cornerRadius(8)
                        .padding(.horizontal)
                } else if let path = solver.foundPath {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Solution (Par \(path.count - 2)):")
                            .font(.custom("ChicagoFLF", size: 16))
                            .foregroundColor(Colors.typewriterBrown)

                        Text(path.joined(separator: " \u{2192} "))
                            .font(.custom("American Typewriter", size: 14))
                            .foregroundColor(.orange)
                            .padding()
                            .background(Color.white.opacity(0.9))
                            .cornerRadius(8)
                    }
                    .padding()
                }

                Spacer()

                Button("Use Current Game Words") {
                    startWord = game.wordChain.first ?? ""
                    endWord = game.targetWord
                }
                .font(.custom("ChicagoFLF", size: 14))
                .padding(.bottom)
            }
            .background(Colors.indexCard)
            .navigationTitle("Solver")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
            .onAppear {
                solver.reset()
            }
        }
    }
}

// MARK: - Solver Model

class SolverModel_iOS: ObservableObject {
    @Published var foundPath: [String]?
    @Published var errorMessage: String?
    @Published var isSearching: Bool = false

    private var dictionary: Set<String> = []
    private var neighborsMap: [String: [String]] = [:]
    private var searchTask: DispatchWorkItem?
    private var isCancelled = false
    private var usingAdvanced = false

    init() {
        loadDictionary(useAdvanced: false)
    }

    deinit {
        isCancelled = true
        searchTask?.cancel()
    }

    func loadDictionary(useAdvanced: Bool) {
        usingAdvanced = useAdvanced

        // Load precomputed neighbors from binary plist (very fast)
        let neighborsURL = useAdvanced ? WordListResources.advancedNeighborsURL : WordListResources.basicNeighborsURL
        guard let url = neighborsURL else {
            errorMessage = "Could not find neighbor map"
            return
        }

        neighborsMap = WordListResources.loadNeighbors(from: url)
        if neighborsMap.isEmpty {
            errorMessage = "Neighbor map is empty"
            return
        }

        // Derive dictionary from neighbor map keys
        dictionary = Set(neighborsMap.keys)

        foundPath = nil
        errorMessage = nil
    }

    func reset() {
        isCancelled = true
        searchTask?.cancel()
        searchTask = nil
        isCancelled = false
        foundPath = nil
        errorMessage = nil
        isSearching = false
    }

    func findPath(from start: String, to end: String) {
        isCancelled = true
        searchTask?.cancel()
        isCancelled = false

        foundPath = nil
        errorMessage = nil
        isSearching = true

        let workItem = DispatchWorkItem { [weak self] in
            guard let self = self else { return }

            if !self.dictionary.contains(start) {
                DispatchQueue.main.async { [weak self] in
                    guard let self = self else { return }
                    self.errorMessage = "'\(start)' is not in the \(self.usingAdvanced ? "advanced" : "basic") dictionary"
                    self.isSearching = false
                }
                return
            }

            if !self.dictionary.contains(end) {
                DispatchQueue.main.async { [weak self] in
                    guard let self = self else { return }
                    self.errorMessage = "'\(end)' is not in the \(self.usingAdvanced ? "advanced" : "basic") dictionary"
                    self.isSearching = false
                }
                return
            }

            if start == end {
                DispatchQueue.main.async { [weak self] in
                    guard let self = self else { return }
                    self.foundPath = [start]
                    self.isSearching = false
                }
                return
            }

            var parent: [String: String?] = [start: nil]
            var queue: [String] = [start]

            while !queue.isEmpty {
                if self.isCancelled { return }

                let current = queue.removeFirst()

                if current == end {
                    var path: [String] = []
                    var node: String? = end
                    while let n = node {
                        path.append(n)
                        node = parent[n] ?? nil
                    }
                    path.reverse()

                    DispatchQueue.main.async { [weak self] in
                        guard let self = self else { return }
                        self.foundPath = path
                        self.isSearching = false
                    }
                    return
                }

                if let neighbors = self.neighborsMap[current] {
                    for neighbor in neighbors where parent[neighbor] == nil {
                        parent[neighbor] = current
                        queue.append(neighbor)
                    }
                }
            }

            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                self.errorMessage = "No path exists between '\(start)' and '\(end)'"
                self.isSearching = false
            }
        }

        searchTask = workItem
        DispatchQueue.global(qos: .userInitiated).async(execute: workItem)
    }
}

// MARK: - Preview

#Preview {
    ContentView_iOS()
        .environmentObject(GameModel())
}

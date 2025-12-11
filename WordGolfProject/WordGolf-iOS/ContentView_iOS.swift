//
//  ContentView_iOS.swift
//  WordGolf-iOS
//
//  Main game view for iOS - matching Mac design
//

import SwiftUI
import WordGolfCore
import GameKit

struct ContentView_iOS: View {
    @EnvironmentObject var game: GameModel
    @StateObject private var gameCenterManager = GameCenterManager.shared
    @State private var hint1Revealed: String? = nil
    @State private var hint2Revealed: String? = nil
    @FocusState private var isInputFocused: Bool
    @State private var showingAbout = false
    @State private var showingHelp = false
    @State private var showingSolver = false
    @State private var showingGameCenter = false

    // Typewriter colors
    private let typewriterBrown = Color(red: 0.25, green: 0.2, blue: 0.15)
    private let typewriterLightBrown = Color(red: 0.4, green: 0.35, blue: 0.3)
    private let woodBrown = Color(red: 0.55, green: 0.4, blue: 0.25)
    private let woodBorderBrown = Color(red: 0.45, green: 0.3, blue: 0.15)

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Background - vertical index card (fills entire window)
                backgroundView(geometry: geometry)

                VStack(spacing: 0) {
                    // Top section with controls
                    VStack(spacing: 16) {
                        // Header row: gear, title, give up
                        headerRow

                        // Hint buttons row
                        hintButtonsRow

                        // Challenge display (word boxes)
                        challengeView

                        // Input section
                        if !game.gameWon {
                            inputSection
                        }
                    }
                    .padding(.top, 8)
                    .padding(.horizontal, 16)

                    // Word chain area with lined paper look
                    wordChainSection
                        .frame(maxHeight: .infinity)
                }
            }
        }
        .onAppear {
            gameCenterManager.authenticate()
        }
        .onChange(of: game.gameWon) { _, won in
            if won && !game.gaveUp && game.lastScore > 0 {
                Task {
                    await gameCenterManager.submitScore(game.lastScore)
                }
            }
        }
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
        .sheet(isPresented: $showingGameCenter) {
            GameCenterView()
        }
    }

    // MARK: - Background
    @ViewBuilder
    private func backgroundView(geometry: GeometryProxy) -> some View {
        if let imagePath = Bundle.main.path(forResource: "index_card", ofType: "jpg"),
           let uiImage = UIImage(contentsOfFile: imagePath) {
            Image(uiImage: uiImage)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .rotationEffect(.degrees(90))
                .frame(minWidth: geometry.size.width, minHeight: geometry.size.height)
                .scaleEffect(1.2)
                .ignoresSafeArea()
        } else {
            Color(red: 0.95, green: 0.93, blue: 0.88)
                .ignoresSafeArea()
        }
    }

    // Ladder brown color
    private let ladderBrown = Color(red: 0.7, green: 0.45, blue: 0.2)

    @State private var showingHelpPopover = false

    // MARK: - Header Row
    private var headerRow: some View {
        ZStack {
            // Title (centered)
            Text("word golf")
                .font(.custom("American Typewriter", size: 38).weight(.semibold).italic())
                .foregroundColor(ladderBrown)
                .padding(.horizontal, 16)
                .padding(.vertical, 6)
                .background(Color.white.opacity(0.85))
                .cornerRadius(8)

            // Gear on left, help on right (symmetrical)
            HStack {
                gearMenu
                Spacer()
                helpButton
            }
        }
    }

    // MARK: - Help Button (to the right of title)
    private var helpButton: some View {
        Button {
            showingHelpPopover.toggle()
        } label: {
            Image(systemName: "questionmark.circle")
                .font(.system(size: 26, weight: .medium))
                .foregroundColor(typewriterBrown)
                .frame(width: 44, height: 44)
        }
        .popover(isPresented: $showingHelpPopover) {
            VStack(alignment: .leading, spacing: 12) {
                Text("How to Play")
                    .font(.custom("American Typewriter", size: 16).bold())
                Text("Transform the Tee Word into the Hole Word by changing one letter at a time. Each swing must be a valid word.")
                    .font(.custom("American Typewriter", size: 14))
                    .foregroundColor(.secondary)

                Text("Example")
                    .font(.custom("American Typewriter", size: 16).bold())
                    .padding(.top, 4)
                Text("HEAD \u{2192} HELD \u{2192} HELL \u{2192} TELL \u{2192} TALL \u{2192} TAIL")
                    .font(.custom("American Typewriter", size: 14))
                    .foregroundColor(.orange)

                Text("Hints")
                    .font(.custom("American Typewriter", size: 16).bold())
                    .padding(.top, 4)
                Text("Hints reveal words from the shortest solution path\u{2014}not necessarily the next word in sequence.")
                    .font(.custom("American Typewriter", size: 14))
                    .foregroundColor(.secondary)
            }
            .padding(20)
            .frame(width: 320)
            .presentationCompactAdaptation(.popover)
        }
    }

    // MARK: - Gear Menu
    private var gearMenu: some View {
        Menu {
            // Difficulty submenu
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

            // Advanced Mode toggle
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

            // Game Center
            Button {
                showingGameCenter = true
            } label: {
                Label("Game Center", systemImage: "gamecontroller")
            }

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
                .foregroundColor(typewriterBrown)
                .frame(width: 44, height: 44)
        }
    }

    // MARK: - Flip/Undo Button (combined - shows flip at start, undo after moves)
    private var flipUndoButton: some View {
        Group {
            if game.canFlip {
                // Flip button at game start
                Button {
                    game.flipDirection()
                } label: {
                    Image(systemName: "arrow.left.arrow.right")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundColor(typewriterBrown)
                        .frame(width: 40, height: 40)
                        .background(Color.white.opacity(0.9))
                        .cornerRadius(8)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(typewriterLightBrown.opacity(0.5), lineWidth: 1)
                        )
                }
            } else {
                // Undo button after moves
                Button {
                    game.undo()
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundColor(typewriterBrown)
                        .frame(width: 40, height: 40)
                        .background(Color.white.opacity(0.9))
                        .cornerRadius(8)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(typewriterLightBrown.opacity(0.5), lineWidth: 1)
                        )
                }
                .disabled(!game.canUndo)
                .opacity(game.canUndo ? 1.0 : 0.4)
            }
        }
    }

    // MARK: - Give Up Button (stamp style)
    private var giveUpButton: some View {
        Button {
            game.giveUp()
        } label: {
            Text("Give Up")
                .font(.custom("American Typewriter", size: 16))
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

    // MARK: - New Game Button
    private var newGameButton: some View {
        Button {
            game.newChallenge()
            resetHints()
        } label: {
            Text("New Game")
                .font(.custom("American Typewriter", size: 16).bold())
                .foregroundColor(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(typewriterBrown)
                .cornerRadius(6)
        }
    }

    // MARK: - Hint Buttons Row (with Give Up)
    private var hintButtonsRow: some View {
        HStack(spacing: 12) {
            hintButton(revealed: hint1Revealed, action: {
                game.getHint()
                if let hint = game.hints.last {
                    hint1Revealed = hint
                }
            })

            hintButton(revealed: hint2Revealed, action: {
                game.getHint()
                if let hint = game.hints.last {
                    hint2Revealed = hint
                }
            })

            Spacer()

            // Flip/Undo button (only when game not won)
            if !game.gameWon {
                flipUndoButton
            }

            // Give Up / New Game button
            if !game.gameWon {
                giveUpButton
            } else {
                newGameButton
            }
        }
    }

    private func hintButton(revealed: String?, action: @escaping () -> Void) -> some View {
        Group {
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
                        .foregroundColor(typewriterBrown)
                        .frame(width: 80, height: 40)
                        .background(Color.white.opacity(0.9))
                        .cornerRadius(8)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(typewriterLightBrown.opacity(0.5), lineWidth: 1)
                        )
                }
                .disabled(!game.canGetHint)
                .opacity(game.canGetHint ? 1.0 : 0.4)
            }
        }
    }

    // MARK: - Challenge View (wood-style word boxes)
    private var challengeView: some View {
        HStack(spacing: 12) {
            woodWordBox(game.currentWord, isTarget: false)

            // Arrow
            Text("\u{00BB}")
                .font(.custom("American Typewriter", size: 24).bold())
                .foregroundColor(woodBrown)

            woodWordBox(game.targetWord, isTarget: true)
        }
    }

    private func woodWordBox(_ word: String, isTarget: Bool) -> some View {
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
                    .stroke(woodBorderBrown, lineWidth: 2)
            )
            .shadow(color: .black.opacity(0.2), radius: 2, x: 1, y: 2)
    }

    // MARK: - Input Section
    private var inputSection: some View {
        HStack(spacing: 8) {
            // Text field with rounded border
            HStack {
                TextField("Enter word", text: $game.currentInput)
                    .font(.custom("American Typewriter", size: 20))
                    .foregroundColor(typewriterBrown)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($isInputFocused)
                    .onSubmit {
                        game.submitWord(game.currentInput)
                    }
                    .onChange(of: game.currentInput) { _, newValue in
                        if newValue.count > 4 {
                            game.currentInput = String(newValue.prefix(4))
                        }
                        game.currentInput = game.currentInput.lowercased()
                    }

                // Arrow button inside the field
                Button {
                    game.submitWord(game.currentInput)
                } label: {
                    Image(systemName: "arrow.right")
                        .font(.system(size: 20, weight: .medium))
                        .foregroundColor(typewriterBrown)
                        .frame(width: 36, height: 36)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color.white.opacity(0.95))
            .cornerRadius(20)
            .overlay(
                RoundedRectangle(cornerRadius: 20)
                    .stroke(typewriterLightBrown.opacity(0.5), lineWidth: 1)
            )
        }
        .padding(.horizontal, 24)
        .onAppear {
            isInputFocused = true
        }
    }

    // MARK: - Word Chain Section (vertical ladder)
    private var wordChainSection: some View {
        VStack(spacing: 12) {
            // Par/Status banner (above ladder)
            parStatusBanner

            // Word ladder content - show optimal path if gave up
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
            .scrollDismissesKeyboard(.interactively)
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
                                .font(.custom("American Typewriter", size: 14))
                                .foregroundColor(typewriterLightBrown)
                        }
                    }
                } else if !game.statusMessage.isEmpty {
                    Text(game.statusMessage)
                        .foregroundColor(.red)
                } else {
                    HStack(spacing: 16) {
                        Text("Par: \(game.par)")
                            .foregroundColor(typewriterLightBrown)
                        Text("High Score: \(game.highScore)")
                            .foregroundColor(typewriterLightBrown)
                        if game.advancedMode {
                            Text("ADV")
                                .font(.custom("American Typewriter", size: 12).bold())
                                .foregroundColor(.orange)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.orange.opacity(0.2))
                                .cornerRadius(4)
                        }
                    }
                }
            }
            .font(.custom("American Typewriter", size: 18).weight(.medium))
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(Color.white.opacity(0.9))
            .cornerRadius(8)
            Spacer()
        }
    }

    private func linedPaperBackground(height: CGFloat) -> some View {
        Canvas { context, size in
            // Draw horizontal lines (subtle blue, matching notebook paper)
            let lineSpacing: CGFloat = 32
            let startY: CGFloat = 24

            var y = startY
            while y < size.height {
                let path = Path { p in
                    p.move(to: CGPoint(x: 20, y: y))
                    p.addLine(to: CGPoint(x: size.width - 20, y: y))
                }
                context.stroke(path, with: .color(Color(red: 0.6, green: 0.75, blue: 0.85).opacity(0.4)), lineWidth: 0.5)
                y += lineSpacing
            }

            // Draw left margin line (subtle red/pink)
            let marginPath = Path { p in
                p.move(to: CGPoint(x: 56, y: 0))
                p.addLine(to: CGPoint(x: 56, y: size.height))
            }
            context.stroke(marginPath, with: .color(Color(red: 0.85, green: 0.6, blue: 0.6).opacity(0.4)), lineWidth: 0.5)
        }
    }

    private func resetHints() {
        hint1Revealed = nil
        hint2Revealed = nil
    }
}

// MARK: - Game Center View
struct GameCenterView: UIViewControllerRepresentable {
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> GKGameCenterViewController {
        let viewController = GKGameCenterViewController(leaderboardID: GameCenterManager.leaderboardID, playerScope: .global, timeScope: .allTime)
        viewController.gameCenterDelegate = context.coordinator
        return viewController
    }

    func updateUIViewController(_ uiViewController: GKGameCenterViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(dismiss: dismiss)
    }

    class Coordinator: NSObject, GKGameCenterControllerDelegate {
        let dismiss: DismissAction

        init(dismiss: DismissAction) {
            self.dismiss = dismiss
        }

        func gameCenterViewControllerDidFinish(_ gameCenterViewController: GKGameCenterViewController) {
            dismiss()
        }
    }
}

// MARK: - Word Ladder View (vertical accordion style)
struct WordLadderView: View {
    let wordChain: [String]
    let targetWord: String
    let isComplete: Bool
    let gaveUp: Bool

    private let ladderColor = Color(red: 0.7, green: 0.45, blue: 0.2)
    private let typewriterBrown = Color(red: 0.25, green: 0.2, blue: 0.15)
    private let fontSize: CGFloat = 32

    var body: some View {
        let displayWords = buildDisplayWords()

        VStack(spacing: 0) {
            ForEach(Array(displayWords.enumerated()), id: \.offset) { index, wordInfo in
                // Show dotted line above target word until game is complete
                // If gave up, solution is shown complete - no dotted lines
                let showDottedTop = wordInfo.isTarget && !isComplete && !gaveUp

                LadderRungView(
                    word: wordInfo.word,
                    isFirst: index == 0,
                    isLast: index == displayWords.count - 1,
                    isTarget: wordInfo.isTarget,
                    isPlaceholder: wordInfo.isPlaceholder && !gaveUp,
                    useDottedTop: showDottedTop,
                    useDottedBottom: wordInfo.isPlaceholder && !gaveUp,
                    ladderColor: ladderColor,
                    typewriterBrown: typewriterBrown,
                    fontSize: fontSize
                )
            }
        }
    }

    private func buildDisplayWords() -> [WordInfo] {
        var words: [WordInfo] = []

        // If gave up, wordChain is the optimal path - show all words
        // Otherwise, show user's progress
        for word in wordChain {
            let isTargetWord = word.lowercased() == targetWord.lowercased()
            let isPlaceholder = false // All words in chain are real
            words.append(WordInfo(word: word, isTarget: isTargetWord, isPlaceholder: isPlaceholder))
        }

        // Add target at bottom if not yet reached and not gave up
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

struct LadderRungView: View {
    let word: String
    let isFirst: Bool
    let isLast: Bool
    let isTarget: Bool
    let isPlaceholder: Bool
    let useDottedTop: Bool
    let useDottedBottom: Bool
    let ladderColor: Color
    let typewriterBrown: Color
    let fontSize: CGFloat

    var body: some View {
        HStack(spacing: 0) {
            // Left rail
            Rectangle()
                .fill(ladderColor)
                .frame(width: 4)

            // Word rung
            VStack(spacing: 0) {
                // Top border (not for first item)
                if !isFirst {
                    if useDottedTop {
                        // Dotted line before target
                        Line()
                            .stroke(style: StrokeStyle(lineWidth: 3, dash: [6, 4]))
                            .foregroundColor(ladderColor)
                            .frame(height: 3)
                    } else {
                        Rectangle()
                            .fill(ladderColor)
                            .frame(height: 3)
                    }
                }

                // Word content
                Text(word)
                    .font(.custom("American Typewriter", size: fontSize).weight(.medium))
                    .foregroundColor(isPlaceholder ? ladderColor.opacity(0.7) : typewriterBrown)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Color.white.opacity(isPlaceholder ? 0.5 : 0.8))

                // Bottom border (only for last item)
                if isLast {
                    if useDottedBottom {
                        Line()
                            .stroke(style: StrokeStyle(lineWidth: 3, dash: [6, 4]))
                            .foregroundColor(ladderColor)
                            .frame(height: 3)
                    } else {
                        Rectangle()
                            .fill(ladderColor)
                            .frame(height: 3)
                    }
                }
            }

            // Right rail
            Rectangle()
                .fill(ladderColor)
                .frame(width: 4)
        }
        .frame(maxWidth: .infinity)
    }
}

// Helper shape for dotted lines
struct Line: Shape {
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
    private let typewriterBrown = Color(red: 0.25, green: 0.2, blue: 0.15)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Intro
                    Group {
                        Text("How to Play Word Golf")
                            .font(.custom("American Typewriter", size: 28).bold())
                            .foregroundColor(typewriterBrown)

                        Text("Word Golf is a puzzle game where you transform a Tee Word (Start) into a Hole Word (End) by changing a single letter at a time. Each swing must form a playable word.")
                            .font(.custom("American Typewriter", size: 17))

                        Text("The Objective")
                            .font(.custom("American Typewriter", size: 20).bold())
                            .foregroundColor(typewriterBrown)
                            .padding(.top, 8)

                        Text("Your goal is to build a chain of words connecting the start and the end.")
                            .font(.custom("American Typewriter", size: 16))

                        VStack(alignment: .leading, spacing: 8) {
                            Text("1. Start: You are given a starting word and a target word.")
                            Text("2. Swing: Change exactly one letter to form a new valid word.")
                            Text("3. Hole Out: Continue until you reach the target word.")
                        }
                        .font(.custom("American Typewriter", size: 16))
                        .foregroundColor(.secondary)
                    }

                    Divider()

                    // Scoring
                    Group {
                        Text("Scoring")
                            .font(.custom("American Typewriter", size: 24).bold())
                            .foregroundColor(typewriterBrown)

                        Text("Unlike real golf, where you want a low score, in Word Golf you want a high score. Your score is determined by the difficulty of the puzzle (the Par) and how efficiently you solve it.")
                            .font(.custom("American Typewriter", size: 16))

                        Text("What is Par?")
                            .font(.custom("American Typewriter", size: 20).bold())
                            .foregroundColor(typewriterBrown)
                            .padding(.top, 8)

                        Text("Every puzzle is generated using a list of common English words. The game calculates the shortest possible path between the two words. The length of this path is Par.")
                            .font(.custom("American Typewriter", size: 16))

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Example: HEAD \u{2192} TAIL")
                                .font(.custom("American Typewriter", size: 16).bold())
                            Text("HEAD \u{2192} HELD \u{2192} HELL \u{2192} TELL \u{2192} TALL \u{2192} TAIL")
                                .font(.custom("American Typewriter", size: 15))
                                .foregroundColor(.orange)
                            Text("Par: 6 (The chain contains 6 words)")
                                .font(.custom("American Typewriter", size: 15))
                                .foregroundColor(.secondary)
                        }
                        .padding(.vertical, 4)
                    }

                    // Normal Mode Scoring
                    Group {
                        Text("Normal Mode Scoring")
                            .font(.custom("American Typewriter", size: 20).bold())
                            .foregroundColor(typewriterBrown)

                        Text("In Normal Mode, puzzles are generated using common words, but you can use any valid Scrabble word (including obscure ones) to find shortcuts.")
                            .font(.custom("American Typewriter", size: 16))

                        VStack(alignment: .leading, spacing: 8) {
                            Text("\u{2022} Match Par: You get points equal to the Par.")
                            Text("\u{2022} Beat Par (Birdie/Eagle): +1 point for every word under Par.")
                            Text("\u{2022} Over Par (Bogey): -1 point for every extra word (minimum: 1).")
                        }
                        .font(.custom("American Typewriter", size: 16))
                        .foregroundColor(.secondary)
                    }

                    // Advanced Mode Scoring
                    Group {
                        Text("Advanced Mode Scoring")
                            .font(.custom("American Typewriter", size: 20).bold())
                            .foregroundColor(typewriterBrown)

                        Text("In Advanced Mode, puzzles use the full word list. Since the game already calculated the shortest path using all available words, it is impossible to beat Par.")
                            .font(.custom("American Typewriter", size: 16))

                        VStack(alignment: .leading, spacing: 8) {
                            Text("\u{2022} Double Points: Solving the puzzle awards 2\u{00D7} Par.")
                            Text("\u{2022} No Penalties: No point deductions for going over Par.")
                        }
                        .font(.custom("American Typewriter", size: 16))
                        .foregroundColor(.secondary)

                        Text("Note: You lose 1 point for each Hint used in either mode.")
                            .font(.custom("American Typewriter", size: 15))
                            .italic()
                            .foregroundColor(.secondary)
                            .padding(.top, 4)
                    }

                    // Difficulty
                    Group {
                        Text("Difficulty Setting")
                            .font(.custom("American Typewriter", size: 20).bold())
                            .foregroundColor(typewriterBrown)

                        Text("The difficulty setting is a limit on how difficult a puzzle might be, but otherwise, the puzzles are generated randomly. It is possible for a puzzle in Unlimited Difficulty, in Advanced mode, to be easy to solve! But don't count on it.")
                            .font(.custom("American Typewriter", size: 16))
                    }

                    Divider()

                    // Game Modes
                    Group {
                        Text("Game Modes & Word Lists")
                            .font(.custom("American Typewriter", size: 24).bold())
                            .foregroundColor(typewriterBrown)

                        Text("Normal Mode")
                            .font(.custom("American Typewriter", size: 20).bold())
                            .foregroundColor(typewriterBrown)

                        VStack(alignment: .leading, spacing: 6) {
                            Text("\u{2022} The Puzzles: Created using a curated list of ~1,300 common 4-letter words.")
                            Text("\u{2022} Your Dictionary: You can input words from a longer ~7,700 word list of valid 4-letter words.")
                            Text("\u{2022} Strategy: Use your knowledge of obscure words to find shortcuts that the \"Common Word\" generator didn't see!")
                        }
                        .font(.custom("American Typewriter", size: 16))
                        .foregroundColor(.secondary)

                        Text("Advanced Mode")
                            .font(.custom("American Typewriter", size: 20).bold())
                            .foregroundColor(typewriterBrown)
                            .padding(.top, 8)

                        VStack(alignment: .leading, spacing: 6) {
                            Text("\u{2022} The Puzzles: Created using the full word list (~7,700 words).")
                            Text("\u{2022} Strategy: Survival. These puzzles can be tricky, and the connections might rely on very rare words.")
                        }
                        .font(.custom("American Typewriter", size: 16))
                        .foregroundColor(.secondary)
                    }

                    Divider()

                    // Examples
                    Group {
                        Text("Examples")
                            .font(.custom("American Typewriter", size: 24).bold())
                            .foregroundColor(typewriterBrown)

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Puzzle: HEAD \u{2192} TAIL (Par 6)")
                                .font(.custom("American Typewriter", size: 16).bold())

                            Text("The \"Common\" Path (Par):")
                                .font(.custom("American Typewriter", size: 15))
                                .padding(.top, 4)
                            Text("HEAD \u{2192} HELD \u{2192} HELL \u{2192} TELL \u{2192} TALL \u{2192} TAIL")
                                .font(.custom("American Typewriter", size: 14))
                                .foregroundColor(.orange)
                            Text("Score: 6 Points")
                                .font(.custom("American Typewriter", size: 15))
                                .foregroundColor(.secondary)

                            Text("The \"Shortcut\" Path (2 Under Par):")
                                .font(.custom("American Typewriter", size: 15))
                                .padding(.top, 8)
                            Text("HEAD \u{2192} TEAD \u{2192} TEAL \u{2192} TAIL")
                                .font(.custom("American Typewriter", size: 14))
                                .foregroundColor(.orange)
                            Text("Score: 8 Points (6 Base + 2 Bonus)")
                                .font(.custom("American Typewriter", size: 15))
                                .foregroundColor(.secondary)
                        }

                        Text("The shorter solution depends on \"TEAD,\" which is an archaic but playable word for \"torch.\"")
                            .font(.custom("American Typewriter", size: 15))
                            .italic()
                            .foregroundColor(.secondary)
                            .padding(.top, 8)
                    }

                    Divider()

                    // History
                    Group {
                        Text("History of the Game")
                            .font(.custom("American Typewriter", size: 24).bold())
                            .foregroundColor(typewriterBrown)

                        Text("Pale Fire")
                            .font(.custom("American Typewriter", size: 20).bold())
                            .foregroundColor(typewriterBrown)

                        Text("The name \"Word Golf\" comes from Vladimir Nabokov's 1962 novel Pale Fire. The narrator, Charles Kinbote, describes the game as a pastime of the poet John Shade:")
                            .font(.custom("American Typewriter", size: 16))

                        Text("\"Some of my records are: hate\u{2014}love in three, lass\u{2014}male in four, and live\u{2014}dead in five (with 'lend' in the middle).\"")
                            .font(.custom("American Typewriter", size: 15))
                            .italic()
                            .foregroundColor(.secondary)
                            .padding(.leading, 16)

                        Text("Lewis Carroll's Doublets")
                            .font(.custom("American Typewriter", size: 20).bold())
                            .foregroundColor(typewriterBrown)
                            .padding(.top, 8)

                        Text("While inspired by Nabokov, the puzzle itself was invented by Lewis Carroll (Charles Dodgson) on Christmas Day, 1877. Originally called \"Word-links,\" he devised it for Julia and Ethel Arnold.")
                            .font(.custom("American Typewriter", size: 16))

                        Text("Carroll published the first puzzles under the name \"Doublets\" in Vanity Fair magazine in 1879. The game became a sensation in Victorian England and has appeared under many names since, including Laddergrams, Paragrams, and Stepword.")
                            .font(.custom("American Typewriter", size: 16))

                        Text("For more on the history and mathematics of word ladders, visit Wikipedia.")
                            .font(.custom("American Typewriter", size: 16))
                            .padding(.top, 8)
                    }
                }
                .padding(24)
            }
            .background(Color(red: 0.95, green: 0.93, blue: 0.88))
            .navigationTitle("How to Play")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - Solver View for iOS
struct SolverView_iOS: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var game: GameModel
    @StateObject private var solver = SolverModel_iOS()
    @State private var startWord: String = ""
    @State private var endWord: String = ""
    @State private var useAdvancedList: Bool = false

    private let typewriterBrown = Color(red: 0.25, green: 0.2, blue: 0.15)
    private let typewriterLightBrown = Color(red: 0.4, green: 0.35, blue: 0.3)

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                // Word list picker
                VStack(spacing: 8) {
                    Text("Word List")
                        .font(.custom("American Typewriter", size: 14))
                        .foregroundColor(typewriterLightBrown)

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

                // Input fields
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
                        .font(.custom("American Typewriter", size: 20))
                        .foregroundColor(typewriterBrown)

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

                // Results
                if solver.isSearching {
                    ProgressView("Searching...")
                        .padding()
                } else if let error = solver.errorMessage {
                    Text(error)
                        .font(.custom("American Typewriter", size: 14))
                        .foregroundColor(.red)
                        .padding()
                        .background(Color.red.opacity(0.1))
                        .cornerRadius(8)
                        .padding(.horizontal)
                } else if let path = solver.foundPath {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Solution (Par \(path.count)):")
                            .font(.custom("American Typewriter", size: 16).bold())
                            .foregroundColor(typewriterBrown)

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

                // Use current game button
                Button("Use Current Game Words") {
                    startWord = game.wordChain.first ?? ""
                    endWord = game.targetWord
                }
                .font(.custom("American Typewriter", size: 14))
                .padding(.bottom)
            }
            .background(Color(red: 0.95, green: 0.93, blue: 0.88))
            .navigationTitle("Solver")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .onAppear {
                solver.reset()
            }
        }
    }
}

// MARK: - Solver Model for iOS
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

        // Use the WordListResources helper from WordGolfCore package
        let url = useAdvanced ? WordListResources.advancedWordListURL : WordListResources.basicWordListURL

        guard let fileURL = url else {
            errorMessage = "Could not find word list"
            return
        }

        dictionary = WordListResources.loadWords(from: fileURL)

        if dictionary.isEmpty {
            errorMessage = "Word list is empty"
            return
        }

        precomputeNeighbors()
        foundPath = nil
        errorMessage = nil
    }

    private func precomputeNeighbors() {
        neighborsMap.removeAll()

        for word in dictionary {
            var neighbors: [String] = []

            for i in 0..<word.count {
                for char in "abcdefghijklmnopqrstuvwxyz" {
                    var chars = Array(word)
                    chars[i] = char
                    let candidate = String(chars)

                    if candidate != word && dictionary.contains(candidate) {
                        neighbors.append(candidate)
                    }
                }
            }

            neighborsMap[word] = neighbors
        }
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

            // BFS with parent pointers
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

#Preview {
    ContentView_iOS()
        .environmentObject(GameModel())
}

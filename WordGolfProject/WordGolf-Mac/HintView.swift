//
//  HintView.swift
//  WordGolf
//
//  Solver window - find the shortest path between any two words
//
//  FONT USAGE:
//  - UI elements use "ChicagoFLF" font (public domain Chicago recreation).
//  - Puzzle words (path results, input fields) use "American Typewriter".
//
//  CROSS-PLATFORM NOTE:
//  The iOS version (SolverView_iOS.swift) cannot use NavigationStack in sheets
//  because iOS 17+ breaks TextField focus when NavigationStack is inside a sheet.
//  See that file and CLAUDE.md for the required pattern.
//

import SwiftUI
import WordGolfCore

struct HintView: View {
    @EnvironmentObject var game: GameModel
    @State private var showingWarning = false
    @Environment(\.dismiss) var dismiss

    // Solver state is now managed by the core GameModel
    @State private var solverStartWord: String = ""
    @State private var solverEndWord: String = ""
    @State private var useAdvancedList: Bool = false

    // FocusState for TextField - see SolverView_iOS.swift for why this is critical on iOS
    @FocusState private var solverStartFieldFocused: Bool

    var body: some View {
        VStack(spacing: 16) {
            // Header
            Text("Solver")
                .font(.custom("ChicagoFLF", size: 28))
                .foregroundColor(WordGolfColors.typewriterBrown)
                .padding(.top, 20)

            Text("Find the shortest path between any two words")
                .font(.custom("ChicagoFLF", size: 13))
                .foregroundColor(WordGolfColors.typewriterLight)

            if !game.gameWon {
                Text("Note: Using the solver will end the current game.")
                    .font(.custom("ChicagoFLF", size: 12))
                    .foregroundColor(.orange)
            }

            Divider()
                .padding(.horizontal, 30)

            // Word list picker
            HStack(spacing: 16) {
                Text("Word List:")
                    .font(.custom("ChicagoFLF", size: 13))
                    .foregroundColor(WordGolfColors.typewriterLight)

                Picker("", selection: $useAdvancedList) {
                    Text("Basic (\(game.basicWordCount) words)").tag(false)
                    Text("Advanced (\(game.advancedWordCount) words)").tag(true)
                }
                .pickerStyle(.segmented)
                .frame(width: 300)
            }

            // Input fields - text fields use American Typewriter for puzzle word input
            HStack(spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Start")
                        .font(.custom("ChicagoFLF", size: 12))
                        .foregroundColor(WordGolfColors.typewriterLight)
                    TextField("e.g., head", text: $solverStartWord)
                        .textFieldStyle(.roundedBorder)
                        .font(.custom("American Typewriter", size: 16))
                        .frame(width: 100)
                        .focused($solverStartFieldFocused)
                        .onChange(of: solverStartWord) { _, new in
                            solverStartWord = String(new.prefix(4)).lowercased()
                        }
                }

                Text("→")
                    .font(.custom("ChicagoFLF", size: 20))
                    .foregroundColor(WordGolfColors.typewriterLight)
                    .padding(.top, 16)

                VStack(alignment: .leading, spacing: 6) {
                    Text("End")
                        .font(.custom("ChicagoFLF", size: 12))
                        .foregroundColor(WordGolfColors.typewriterLight)
                    TextField("e.g., tail", text: $solverEndWord)
                        .textFieldStyle(.roundedBorder)
                        .font(.custom("American Typewriter", size: 16))
                        .frame(width: 100)
                        .onChange(of: solverEndWord) { _, new in
                            solverEndWord = String(new.prefix(4)).lowercased()
                        }
                }
            }

            // Buttons row
            HStack(spacing: 16) {
                // Find Path button
                if game.gameWon {
                    Button(action: { solve() }) {
                        Text("Find Path")
                            .font(.custom("ChicagoFLF", size: 14))
                            .foregroundColor(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(WordGolfColors.typewriterBrown)
                            .cornerRadius(6)
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut(.return, modifiers: [])
                    .disabled(solverStartWord.count != 4 || solverEndWord.count != 4 || game.solverIsSearching)
                    .opacity(solverStartWord.count == 4 && solverEndWord.count == 4 && !game.solverIsSearching ? 1.0 : 0.5)
                } else {
                    Button(action: { showingWarning = true }) {
                        Text("Find Path")
                            .font(.custom("ChicagoFLF", size: 14))
                            .foregroundColor(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(WordGolfColors.typewriterBrown)
                            .cornerRadius(6)
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut(.return, modifiers: [])
                    .disabled(solverStartWord.count != 4 || solverEndWord.count != 4 || game.solverIsSearching)
                    .opacity(solverStartWord.count == 4 && solverEndWord.count == 4 && !game.solverIsSearching ? 1.0 : 0.5)
                }

                // Use Current Puzzle button
                Button {
                    useAdvancedList = game.advancedMode
                    solverStartWord = game.wordChain.first ?? game.currentWord
                    solverEndWord = game.targetWord
                } label: {
                    Text("Use Current Puzzle")
                        .font(.custom("ChicagoFLF", size: 14))
                        .foregroundColor(WordGolfColors.typewriterBrown)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Color.white)
                        .cornerRadius(6)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(WordGolfColors.typewriterLight, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
            }

            Divider()
                .padding(.horizontal, 30)

            // Results area
            ScrollView {
                VStack(alignment: .center, spacing: 16) {
                    if game.solverIsSearching {
                        HStack(spacing: 10) {
                            ProgressView()
                                .scaleEffect(0.8)
                            Text("Searching...")
                                .font(.custom("ChicagoFLF", size: 14))
                                .foregroundColor(WordGolfColors.typewriterLight)
                        }
                        .padding()
                    } else if let error = game.solverErrorMessage {
                        Text(error)
                            .font(.custom("ChicagoFLF", size: 14))
                            .foregroundColor(.red)
                            .padding()
                            .background(Color.red.opacity(0.1))
                            .cornerRadius(8)
                    } else if let path = game.solverFoundPath {
                        VStack(spacing: 12) {
                            // Success header
                            HStack(spacing: 8) {
                                Text("✓")
                                    .foregroundColor(.green)
                                Text("Path Found")
                                    .font(.custom("ChicagoFLF", size: 16))
                                    .foregroundColor(.green)
                                Text("•")
                                    .foregroundColor(WordGolfColors.typewriterLight)
                                Text("Par \(max(0, path.count - 2))")
                                    .font(.custom("ChicagoFLF", size: 14))
                                    .foregroundColor(WordGolfColors.typewriterLight)
                            }

                            // Path display - puzzle words use American Typewriter
                            FlowLayout(spacing: 6) {
                                ForEach(0..<path.count, id: \.self) { index in
                                    HStack(spacing: 4) {
                                        Text(path[index].uppercased())
                                            .font(.custom("American Typewriter", size: 14).bold())
                                            .foregroundColor(WordGolfColors.typewriterBrown)
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 6)
                                            .background(
                                                (index == 0 || index == path.count - 1) ?
                                                Color.orange.opacity(0.3) : Color.white
                                            )
                                            .cornerRadius(4)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 4)
                                                    .stroke(
                                                        (index == 0 || index == path.count - 1) ?
                                                        Color.orange.opacity(0.5) : WordGolfColors.typewriterLight.opacity(0.5),
                                                        lineWidth: 1
                                                    )
                                            )

                                        if index < path.count - 1 {
                                            Text("→")
                                                .font(.custom("ChicagoFLF", size: 14))
                                                .foregroundColor(WordGolfColors.typewriterLight)
                                        }
                                    }
                                }
                            }
                        }
                        .padding(16)
                        .background(WordGolfColors.indexCard)
                        .cornerRadius(8)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(WordGolfColors.typewriterLight.opacity(0.3), lineWidth: 1)
                        )
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 20)
            }

            Spacer()
        }
        .frame(minWidth: 500, minHeight: 400)
        .background(WordGolfColors.indexCard)
        .alert("Use Solver and End Game?", isPresented: $showingWarning) {
            Button("Cancel", role: .cancel) { }
            Button("Use Solver", role: .destructive) {
                endGameAndUseSolver()
            }
        } message: {
            Text("Using the solver will immediately end the current game and show you its solution. You won't be able to continue playing this puzzle.")
        }
        .onAppear {
            solverStartWord = ""
            solverEndWord = ""
            game.resetSolver()
            solverStartFieldFocused = true
        }
        .onChange(of: solverStartWord) { _, _ in game.resetSolver() }
        .onChange(of: solverEndWord) { _, _ in game.resetSolver() }
        .onChange(of: useAdvancedList) { _, _ in game.resetSolver() }
        .onDisappear {
            // Cancel any search when the view is dismissed
            game.resetSolver()
        }
    }

    private func solve() {
        game.findPathForSolver(from: solverStartWord, to: solverEndWord, useAdvanced: useAdvancedList)
    }

    private func endGameAndUseSolver() {
        // End the current game
        if !game.gameWon {
            game.giveUp()
        }

        // Now find the path for the solver query
        solve()
    }
}

// Simple flow layout for wrapping words
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let result = FlowResult(in: proposal.width ?? 0, subviews: subviews, spacing: spacing)
        return result.size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = FlowResult(in: bounds.width, subviews: subviews, spacing: spacing)
        for (index, subview) in subviews.enumerated() {
            subview.place(at: CGPoint(x: bounds.minX + result.positions[index].x,
                                     y: bounds.minY + result.positions[index].y),
                         proposal: ProposedViewSize(result.sizes[index]))
        }
    }

    struct FlowResult {
        var size: CGSize = .zero
        var positions: [CGPoint] = []
        var sizes: [CGSize] = []

        init(in maxWidth: CGFloat, subviews: Subviews, spacing: CGFloat) {
            var x: CGFloat = 0
            var y: CGFloat = 0
            var lineHeight: CGFloat = 0

            for subview in subviews {
                let size = subview.sizeThatFits(.unspecified)

                if x + size.width > maxWidth && x > 0 {
                    x = 0
                    y += lineHeight + spacing
                    lineHeight = 0
                }

                positions.append(CGPoint(x: x, y: y))
                sizes.append(size)

                lineHeight = max(lineHeight, size.height)
                x += size.width + spacing
                self.size.width = max(self.size.width, x - spacing)
            }

            self.size.height = y + lineHeight
        }
    }
}

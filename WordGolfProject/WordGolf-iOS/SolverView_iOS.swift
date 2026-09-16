//
//  SolverView_iOS.swift
//  WordGolf-iOS
//
//  Solver view for finding shortest paths between words
//

import SwiftUI
import WordGolfCore

// CRITICAL: TextField Focus in iOS Sheets - DO NOT USE NavigationStack
// =====================================================================
// iOS 17+ has TWO issues with TextFields in .sheet() presentations:
//
// 1. NavigationStack BREAKS TextField focus in sheets. The keyboard will
//    not appear and users cannot type. This view uses a custom header
//    instead of NavigationStack to avoid this issue.
//
// 2. TextFields require explicit @FocusState management in sheets.
//    Without it, the keyboard won't appear automatically.
//
// Required pattern:
//   - Do NOT wrap sheet content in NavigationStack (use custom header)
//   - Declare: @FocusState private var activeField: Field?
//   - Apply:   .focused($activeField, equals: .fieldName) on each TextField
//   - Activate: Set activeField in onAppear (with 0.5s delay for sheet animation)
//
// DO NOT REMOVE this pattern or add NavigationStack - it will break text input.
// This has caused multiple regressions. See CLAUDE.md for full context.

struct SolverView_iOS: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var game: GameModel
    @State private var startWord: String = ""
    @State private var endWord: String = ""
    @State private var useAdvancedList: Bool = false

    // Focus state for TextField - REQUIRED for keyboard to appear in sheets
    // WARNING: NavigationStack inside sheets breaks TextField focus in iOS 17+
    // This view intentionally avoids NavigationStack for this reason.
    @FocusState private var activeField: Field?

    enum Field: Hashable {
        case start, end
    }

    var body: some View {
        VStack(spacing: 0) {
            // Custom header (no NavigationStack - it breaks TextField focus in sheets)
            HStack {
                Text("Solver")
                    .font(.custom("ChicagoFLF", size: 20))
                    .foregroundColor(Color(red: 0.25, green: 0.2, blue: 0.15))
                Spacer()
                Button("Done") { dismiss() }
                    .font(.custom("ChicagoFLF", size: 16))
            }
            .padding()
            .background(Color(red: 0.92, green: 0.90, blue: 0.85))

            VStack(spacing: 16) {
                VStack(spacing: 8) {
                    Text("Word List")
                        .font(.custom("ChicagoFLF", size: 14))
                        .foregroundColor(Color(red: 0.4, green: 0.35, blue: 0.3))

                    Picker("", selection: $useAdvancedList) {
                        Text("Basic (\(game.basicWordCount))").tag(false)
                        Text("Advanced (\(game.advancedWordCount))").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal)
                }
                .padding(.top)

                HStack(spacing: 12) {
                    TextField("Start", text: $startWord)
                        .textFieldStyle(.roundedBorder)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .frame(width: 100)
                        .focused($activeField, equals: .start)
                        .onChange(of: startWord) { _, newValue in
                            startWord = String(newValue.prefix(4)).lowercased()
                        }
                        .onSubmit {
                            activeField = .end
                        }

                    Text("\u{2192}")
                        .font(.custom("ChicagoFLF", size: 20))
                        .foregroundColor(Color(red: 0.25, green: 0.2, blue: 0.15))

                    TextField("End", text: $endWord)
                        .textFieldStyle(.roundedBorder)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .frame(width: 100)
                        .focused($activeField, equals: .end)
                        .onChange(of: endWord) { _, newValue in
                            endWord = String(newValue.prefix(4)).lowercased()
                        }
                        .onSubmit {
                            if startWord.count == 4 && endWord.count == 4 {
                                game.findPathForSolver(from: startWord, to: endWord, useAdvanced: useAdvancedList)
                            }
                        }

                    Button("Solve") {
                        activeField = nil  // Dismiss keyboard
                        game.findPathForSolver(from: startWord, to: endWord, useAdvanced: useAdvancedList)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(startWord.count != 4 || endWord.count != 4 || game.solverIsSearching)
                }
                .padding(.horizontal)

                if game.solverIsSearching {
                    ProgressView("Searching...")
                        .padding()
                } else if let error = game.solverErrorMessage {
                    Text(error)
                        .font(.custom("ChicagoFLF", size: 14))
                        .foregroundColor(.red)
                        .padding()
                        .background(Color.red.opacity(0.1))
                        .cornerRadius(8)
                        .padding(.horizontal)
                } else if let path = game.solverFoundPath {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Solution (Par \(max(0, path.count - 2))):")
                            .font(.custom("ChicagoFLF", size: 16))
                            .foregroundColor(Color(red: 0.25, green: 0.2, blue: 0.15))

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
                    useAdvancedList = game.advancedMode
                    startWord = game.wordChain.first ?? ""
                    endWord = game.targetWord
                }
                .font(.custom("ChicagoFLF", size: 14))
                .padding(.bottom)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(red: 0.95, green: 0.93, blue: 0.88))
        }
        .onAppear {
            game.resetSolver()
            // Delay focus to allow sheet presentation animation to complete
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                activeField = .start
            }
        }
        .onChange(of: startWord) { _, _ in game.resetSolver() }
        .onChange(of: endWord) { _, _ in game.resetSolver() }
        .onChange(of: useAdvancedList) { _, _ in game.resetSolver() }
        .onDisappear {
            game.resetSolver()
        }
    }
}

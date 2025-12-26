//
//  HelpView_iOS.swift
//  WordGolf-iOS
//
//  Help system and quick help popover for iOS
//

import SwiftUI
import WordGolfCore

// MARK: - Quick Help Popover

struct QuickHelpPopover: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("How to Play")
                .font(.custom("ChicagoFLF", size: 16))
            Text("Transform the Tee Word into the Hole Word by changing one letter at a time. Each swing must be a valid word.")
                .font(.system(size: 14))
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
                .font(.system(size: 14))
                .foregroundColor(.secondary)
        }
        .padding(20)
        .frame(width: 320)
        .presentationCompactAdaptation(.popover)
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
            .background(WordGolfColors.indexCard)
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
                .font(.custom("ChicagoFLF", size: 22))
                .foregroundColor(WordGolfColors.typewriterBrown)

            Text("Word Golf is a puzzle game where you transform a Tee Word (Start) into a Hole Word (End) by changing a single letter at a time. Each swing must form a playable word.")
                .font(.body)

            Text("The Objective")
                .font(.custom("ChicagoFLF", size: 17))
                .foregroundColor(WordGolfColors.typewriterBrown)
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
                .font(.custom("ChicagoFLF", size: 20))
                .foregroundColor(WordGolfColors.typewriterBrown)

            Text("Unlike real golf, where you want a low score, in Word Golf you want a high score. Your score is determined by the difficulty of the puzzle (the Par) and how efficiently you solve it.")
                .font(.body)

            Text("What is Par?")
                .font(.custom("ChicagoFLF", size: 17))
                .foregroundColor(WordGolfColors.typewriterBrown)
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
                .font(.custom("ChicagoFLF", size: 17))
                .foregroundColor(WordGolfColors.typewriterBrown)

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
                .font(.custom("ChicagoFLF", size: 17))
                .foregroundColor(WordGolfColors.typewriterBrown)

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
                .font(.custom("ChicagoFLF", size: 17))
                .foregroundColor(WordGolfColors.typewriterBrown)

            Text("The difficulty setting is a limit on how difficult a puzzle might be, but otherwise, the puzzles are generated randomly. It is possible for a puzzle in Unlimited Difficulty, in Advanced mode, to be easy to solve! But don't count on it.")
                .font(.body)
        }
    }

    private var gameModesSection: some View {
        Group {
            Text("Game Modes & Word Lists")
                .font(.custom("ChicagoFLF", size: 20))
                .foregroundColor(WordGolfColors.typewriterBrown)

            Text("Normal Mode")
                .font(.custom("ChicagoFLF", size: 17))
                .foregroundColor(WordGolfColors.typewriterBrown)

            VStack(alignment: .leading, spacing: 6) {
                Text("\u{2022} The Puzzles: Created using a curated list of ~1,300 common 4-letter words.")
                Text("\u{2022} Your Dictionary: You can input words from a longer ~7,700 word list of valid 4-letter words.")
                Text("\u{2022} Strategy: Use your knowledge of obscure words to find shortcuts that the \"Common Word\" generator didn't see!")
            }
            .font(.body)
            .foregroundColor(.secondary)

            Text("Advanced Mode")
                .font(.custom("ChicagoFLF", size: 17))
                .foregroundColor(WordGolfColors.typewriterBrown)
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
                .font(.custom("ChicagoFLF", size: 20))
                .foregroundColor(WordGolfColors.typewriterBrown)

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
                .font(.custom("ChicagoFLF", size: 20))
                .foregroundColor(WordGolfColors.typewriterBrown)

            Text("Pale Fire")
                .font(.custom("ChicagoFLF", size: 17))
                .foregroundColor(WordGolfColors.typewriterBrown)

            Text("The name \"Word Golf\" comes from Vladimir Nabokov's 1962 novel Pale Fire. The narrator, Charles Kinbote, describes the game as a pastime of the poet John Shade:")
                .font(.body)

            Text("\"Some of my records are: hate\u{2014}love in three, lass\u{2014}male in four, and live\u{2014}dead in five (with 'lend' in the middle).\"")
                .font(.subheadline)
                .italic()
                .foregroundColor(.secondary)
                .padding(.leading, 16)

            Text("Lewis Carroll's Doublets")
                .font(.custom("ChicagoFLF", size: 17))
                .foregroundColor(WordGolfColors.typewriterBrown)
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
                .font(.custom("ChicagoFLF", size: 20))
                .foregroundColor(WordGolfColors.typewriterBrown)

            Text("Design Elements")
                .font(.custom("ChicagoFLF", size: 17))
                .foregroundColor(WordGolfColors.typewriterBrown)

            Text("The butterfly icon was inspired by Nabokov's invented species Vanessa incognita, which he sketched in a copy of Pale Fire inscribed to his wife Vera. Nabokov was a serious lepidopterist who discovered and named actual butterfly species during his lifetime.")
                .font(.body)

            Text("The index card background evokes the kind of ruled index cards Nabokov famously used to write his novels, composing scenes out of order and rearranging them as needed.")
                .font(.body)
                .padding(.top, 4)

            Text("Typography")
                .font(.custom("ChicagoFLF", size: 17))
                .foregroundColor(WordGolfColors.typewriterBrown)
                .padding(.top, 8)

            Text("The user interface uses [ChicagoFLF](https://fontlibrary.org/en/font/chicagoflf), a public domain recreation of the classic Macintosh Chicago bitmap font designed by Susan Kare. Puzzle words use American Typewriter.")
                .font(.body)
                .tint(.blue)
        }
    }
}

// MARK: - About View

struct AboutView_iOS: View {
    @Environment(\.dismiss) private var dismiss

    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Spacer()

                // Clickable app icon
                Link(destination: URL(string: "https://www.bergmayer.net/wordgolf")!) {
                    Image("AboutIcon")
                        .resizable()
                        .frame(width: 128, height: 128)
                        .clipShape(RoundedRectangle(cornerRadius: 24))
                }

                Text("Word Golf")
                    .font(.custom("ChicagoFLF", size: 24))

                Text("Transform one word into another by changing one letter at a time.")
                    .font(.body)
                    .multilineTextAlignment(.center)
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 40)

                VStack(spacing: 4) {
                    Text("Version \(version)")
                    Text("Copyright 2025 John Bergmayer")
                    Text("Licensed under GPL 3.0")
                }
                .font(.footnote)
                .foregroundColor(.secondary)

                Spacer()
            }
            .frame(maxWidth: .infinity)
            .background(WordGolfColors.indexCard)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
    }
}

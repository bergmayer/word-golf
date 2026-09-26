//
//  WordGolfApp.swift
//  WordGolf
//
//  Main application entry point with menu bar
//

import SwiftUI
import WordGolfCore

@main
struct WordGolfApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var gameModel = GameModel()
    @Environment(\.openWindow) private var openWindow

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(gameModel)
        }
        .windowStyle(.hiddenTitleBar)
        .windowToolbarStyle(.unified)
        .defaultSize(width: 900, height: 502)
        .windowResizability(.contentSize)
        .commands {
            // File menu
            CommandGroup(replacing: .newItem) {
                Button("New Game") {
                    gameModel.newChallenge()
                }
                .keyboardShortcut("n", modifiers: .command)

                Divider()

                Menu("Difficulty") {
                    ForEach(DifficultyLevel.allCases) { level in
                        Toggle(level.displayName, isOn: Binding(
                            get: { gameModel.difficulty == level },
                            set: { if $0 { gameModel.setDifficulty(level) } }
                        ))
                    }
                }

                Toggle("Advanced Mode", isOn: Binding(
                    get: { gameModel.advancedMode },
                    set: { gameModel.setAdvancedMode($0) }
                ))

                Divider()

                Button("Flip Direction") {
                    gameModel.flipDirection()
                }
                .keyboardShortcut("f", modifiers: .command)
                .disabled(!gameModel.canFlip)

                Button("Statistics...") { openWindow(id: "statistics") }

                Button("Route Hint (1 point)") { gameModel.getHint(kind: .routeWord) }
                    .disabled(!gameModel.canGetRouteHint)

                Button("Solver...") {
                    openWindow(id: "hint")
                }
                .keyboardShortcut("s", modifiers: [.command, .shift])

                Divider()

                Button("Give Up") {
                    gameModel.giveUp()
                }
                .keyboardShortcut("g", modifiers: [.command, .shift])
                .disabled(!gameModel.canPlay)
            }

            // Preserve standard text editing undo in the word and solver fields.
            CommandGroup(after: .undoRedo) {
                Button("Undo Last Word") {
                    gameModel.undo()
                }
                .keyboardShortcut("z", modifiers: [.command, .option])
                .disabled(!gameModel.canUndo)
            }

            // Help menu additions
            CommandGroup(replacing: .help) {
                Button("Word Golf Help") {
                    showHistoryWindow()
                }
            }

            // About menu in Application menu
            CommandGroup(replacing: .appInfo) {
                Button("About Word Golf") {
                    showAboutWindow()
                }
            }
        }

        Window("Statistics", id: "statistics") {
            GameStatisticsView(game: gameModel)
        }
        .defaultSize(width: 440, height: 480)

        // Solver window
        Window("Solver", id: "hint") {
            HintView()
                .environmentObject(gameModel)
        }
        .defaultSize(width: 550, height: 500)
        .windowResizability(.contentSize)
    }

    private func showAboutWindow() {
        // Reuse existing window if available
        if let appDelegate = NSApplication.shared.delegate as? AppDelegate,
           let existingWindow = appDelegate.aboutWindow {
            existingWindow.makeKeyAndOrderFront(nil)
            return
        }

        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"

        // Create custom about window
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 300, height: 280),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "About Word Golf"
        window.center()
        window.isReleasedWhenClosed = false

        // Store in AppDelegate
        if let appDelegate = NSApplication.shared.delegate as? AppDelegate {
            appDelegate.aboutWindow = window
        }

        // Create content view
        let contentView = NSView(frame: window.contentView!.bounds)
        contentView.wantsLayer = true

        // App icon as clickable image
        let iconSize: CGFloat = 128
        let iconImageView = NSImageView(frame: NSRect(
            x: (300 - iconSize) / 2,
            y: 280 - iconSize - 20,
            width: iconSize,
            height: iconSize
        ))
        iconImageView.image = NSApp.applicationIconImage
        iconImageView.imageScaling = .scaleProportionallyUpOrDown
        iconImageView.toolTip = "Visit www.bergmayer.net/wordgolf"

        // Add click gesture
        let clickGesture = NSClickGestureRecognizer(target: NSApplication.shared.delegate, action: #selector(AppDelegate.openWebsite))
        iconImageView.addGestureRecognizer(clickGesture)

        // Make cursor change to hand on hover
        let trackingArea = NSTrackingArea(
            rect: iconImageView.bounds,
            options: [.mouseEnteredAndExited, .activeAlways],
            owner: iconImageView,
            userInfo: nil
        )
        iconImageView.addTrackingArea(trackingArea)

        contentView.addSubview(iconImageView)

        // Title
        let titleLabel = NSTextField(labelWithString: "Word Golf")
        titleLabel.font = NSFont(name: "ChicagoFLF", size: 18) ?? NSFont.systemFont(ofSize: 18, weight: .semibold)
        titleLabel.alignment = .center
        titleLabel.frame = NSRect(x: 0, y: 280 - iconSize - 55, width: 300, height: 24)
        contentView.addSubview(titleLabel)

        // Description
        let descLabel = NSTextField(wrappingLabelWithString: "Transform one word into another by changing one letter at a time.")
        descLabel.font = NSFont.systemFont(ofSize: 12)
        descLabel.alignment = .center
        descLabel.textColor = NSColor.secondaryLabelColor
        descLabel.frame = NSRect(x: 20, y: 280 - iconSize - 95, width: 260, height: 34)
        contentView.addSubview(descLabel)

        // Version and copyright
        let infoText = "Version \(version)\nCopyright 2025 John Bergmayer\nLicensed under GPL 3.0"
        let infoLabel = NSTextField(labelWithString: infoText)
        infoLabel.font = NSFont.systemFont(ofSize: 11)
        infoLabel.alignment = .center
        infoLabel.textColor = NSColor.secondaryLabelColor
        infoLabel.maximumNumberOfLines = 3
        infoLabel.frame = NSRect(x: 0, y: 15, width: 300, height: 50)
        contentView.addSubview(infoLabel)

        window.contentView = contentView
        window.makeKeyAndOrderFront(nil)
    }

    private func showHistoryWindow() {
        // Reuse existing window if available
        if let appDelegate = NSApplication.shared.delegate as? AppDelegate,
           let existingWindow = appDelegate.helpWindow {
            existingWindow.makeKeyAndOrderFront(nil)
            return
        }

        // Create a window to display the help
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 700, height: 850),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "How to Play Word Golf"
        window.center()
        window.isReleasedWhenClosed = false

        // Store in AppDelegate
        if let appDelegate = NSApplication.shared.delegate as? AppDelegate {
            appDelegate.helpWindow = window
        }

        // Create text view
        let scrollView = NSScrollView(frame: window.contentView!.bounds)
        scrollView.autoresizingMask = [.width, .height]
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false

        let textView = NSTextView(frame: scrollView.bounds)
        textView.autoresizingMask = [.width]
        textView.isEditable = false
        textView.isSelectable = true
        textView.textContainerInset = NSSize(width: 30, height: 30)
        textView.backgroundColor = NSColor.textBackgroundColor
        textView.drawsBackground = true

        // Create attributed string with formatting
        let attributedText = NSMutableAttributedString()

        // Styles - using ChicagoFLF font (public domain Chicago recreation)
        let titleFont = NSFont(name: "ChicagoFLF", size: 24) ?? NSFont.systemFont(ofSize: 24, weight: .light)
        let titleParagraph = NSMutableParagraphStyle()
        titleParagraph.alignment = .natural
        titleParagraph.paragraphSpacing = 8

        let headingFont = NSFont(name: "ChicagoFLF", size: 18) ?? NSFont.systemFont(ofSize: 18, weight: .semibold)
        let headingParagraph = NSMutableParagraphStyle()
        headingParagraph.alignment = .natural
        headingParagraph.paragraphSpacing = 2
        headingParagraph.paragraphSpacingBefore = 10

        let subheadingFont = NSFont(name: "ChicagoFLF", size: 14) ?? NSFont.systemFont(ofSize: 14, weight: .semibold)
        let subheadingParagraph = NSMutableParagraphStyle()
        subheadingParagraph.alignment = .natural
        subheadingParagraph.paragraphSpacing = 2
        subheadingParagraph.paragraphSpacingBefore = 6

        let bodyFont = NSFont.systemFont(ofSize: 13)
        let bodyParagraph = NSMutableParagraphStyle()
        bodyParagraph.alignment = .natural
        bodyParagraph.paragraphSpacing = 2
        bodyParagraph.lineSpacing = 1

        let bulletParagraph = NSMutableParagraphStyle()
        bulletParagraph.alignment = .natural
        bulletParagraph.paragraphSpacing = 2
        bulletParagraph.lineSpacing = 1
        bulletParagraph.headIndent = 20
        bulletParagraph.firstLineHeadIndent = 0

        let exampleFont = NSFont.monospacedSystemFont(ofSize: 13, weight: .medium)

        let quoteParagraph = NSMutableParagraphStyle()
        quoteParagraph.alignment = .natural
        quoteParagraph.paragraphSpacing = 2
        quoteParagraph.firstLineHeadIndent = 20
        quoteParagraph.headIndent = 20
        quoteParagraph.tailIndent = -20

        let italicDescriptor = bodyFont.fontDescriptor.withSymbolicTraits(.italic)
        let italicFont = NSFont(descriptor: italicDescriptor, size: 13) ?? bodyFont

        // Main title
        attributedText.append(NSAttributedString(string: "How to Play Word Golf\n", attributes: [
            .font: titleFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: titleParagraph
        ]))

        // Intro
        attributedText.append(NSAttributedString(string: "Word Golf is a puzzle game where you transform a Tee Word (Start) into a Hole Word (End) by changing a single letter at a time. Each swing must form a playable word.\n", attributes: [
            .font: bodyFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: bodyParagraph
        ]))

        // The Objective
        attributedText.append(NSAttributedString(string: "The Objective\n", attributes: [
            .font: subheadingFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: subheadingParagraph
        ]))

        attributedText.append(NSAttributedString(string: """
        Your goal is to build a chain of words connecting the start and the end.
        1. Start: You are given a starting word and a target word.
        2. Swing: Change exactly one letter to form a new valid word.
        3. Hole Out: Continue until you reach the target word.\n
        """, attributes: [
            .font: bodyFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: bodyParagraph
        ]))

        // Scoring
        attributedText.append(NSAttributedString(string: "Scoring\n", attributes: [
            .font: headingFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: headingParagraph
        ]))

        attributedText.append(NSAttributedString(string: "Higher scores are better.\n", attributes: [
            .font: bodyFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: bodyParagraph
        ]))

        // What is Par?
        attributedText.append(NSAttributedString(string: "What is Par?\n", attributes: [
            .font: subheadingFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: subheadingParagraph
        ]))

        attributedText.append(NSAttributedString(string: "Par is the number of intermediate words on the shortest route in the selected mode’s dictionary. The final move into the hole is automatic.\n", attributes: [
            .font: bodyFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: bodyParagraph
        ]))

        attributedText.append(NSAttributedString(string: "Example: HEAD \u{2192} TAIL\nNormal par path: ", attributes: [
            .font: bodyFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: bodyParagraph
        ]))
        attributedText.append(NSAttributedString(string: "HEAD \u{2192} HELD \u{2192} HELL \u{2192} TELL \u{2192} TALL \u{2192} TAIL\n", attributes: [
            .font: exampleFont,
            .foregroundColor: NSColor.systemOrange,
            .paragraphStyle: bodyParagraph
        ]))
        attributedText.append(NSAttributedString(string: "Par: 4 (Four words are played between tee and hole)\n", attributes: [
            .font: bodyFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: bodyParagraph
        ]))

        // Normal Mode Scoring
        attributedText.append(NSAttributedString(string: "Normal Mode Scoring\n", attributes: [
            .font: subheadingFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: subheadingParagraph
        ]))

        attributedText.append(NSAttributedString(string: "Normal mode uses curated endpoints and the basic dictionary for par. You can play words from the full game dictionary to beat par.\n", attributes: [
            .font: bodyFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: bodyParagraph
        ]))

        attributedText.append(NSAttributedString(string: """
        \u{2022} Match Par: You get points equal to the Par.
        \u{2022} Beat Par (Birdie/Eagle): +1 point for every word under Par.
        \u{2022} Over Par (Bogey): -1 point for every extra word (minimum score: 1).\n
        """, attributes: [
            .font: bodyFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: bulletParagraph
        ]))

        // Advanced Mode Scoring
        attributedText.append(NSAttributedString(string: "Advanced Mode Scoring\n", attributes: [
            .font: subheadingFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: subheadingParagraph
        ]))

        attributedText.append(NSAttributedString(string: "Advanced mode uses the full game dictionary for par, so you cannot beat par.\n", attributes: [
            .font: bodyFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: bodyParagraph
        ]))

        attributedText.append(NSAttributedString(string: """
        \u{2022} Double Points: Solving the puzzle awards 2\u{00D7} Par.
        \u{2022} No Penalties: No point deductions for going over Par.\n
        """, attributes: [
            .font: bodyFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: bulletParagraph
        ]))

        attributedText.append(NSAttributedString(string: "Hints deduct 1 point each, with a minimum score of 1. Two hints per puzzle. Progress saves automatically; statistics are separate for each mode.\n", attributes: [
            .font: bodyFont,
            .foregroundColor: NSColor.secondaryLabelColor,
            .paragraphStyle: bodyParagraph
        ]))

        // Difficulty Setting
        attributedText.append(NSAttributedString(string: "Difficulty Setting\n", attributes: [
            .font: subheadingFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: subheadingParagraph
        ]))

        attributedText.append(NSAttributedString(string: "Difficulty sets the maximum par. Unlimited removes that limit.\n", attributes: [
            .font: bodyFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: bodyParagraph
        ]))

        // Game Modes & Word Lists
        attributedText.append(NSAttributedString(string: "Game Modes & Word Lists\n", attributes: [
            .font: headingFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: headingParagraph
        ]))

        attributedText.append(NSAttributedString(string: "Normal Mode\n", attributes: [
            .font: subheadingFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: subheadingParagraph
        ]))

        attributedText.append(NSAttributedString(string: """
        \u{2022} The Puzzles: Curated start and target words, with par paths through the basic dictionary.
        \u{2022} Your Dictionary: You can input words from the full game dictionary of about 5,500 words.
        \u{2022} Strategy: Use your knowledge of obscure words to find shortcuts!\n
        """, attributes: [
            .font: bodyFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: bulletParagraph
        ]))

        attributedText.append(NSAttributedString(string: "Advanced Mode\n", attributes: [
            .font: subheadingFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: subheadingParagraph
        ]))

        attributedText.append(NSAttributedString(string: """
        \u{2022} The Puzzles: Created using the full game dictionary (~5,500 words).
        \u{2022} Your Dictionary: Full game dictionary.
        \u{2022} Strategy: Survival. These puzzles can be tricky!\n
        """, attributes: [
            .font: bodyFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: bulletParagraph
        ]))

        // Examples
        attributedText.append(NSAttributedString(string: "Examples\n", attributes: [
            .font: headingFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: headingParagraph
        ]))

        attributedText.append(NSAttributedString(string: "The \"Beat the Par\" Shortcut (Normal Mode)\n", attributes: [
            .font: subheadingFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: subheadingParagraph
        ]))

        attributedText.append(NSAttributedString(string: "Puzzle: HEAD \u{2192} TAIL (Par 4)\nThe \"Common\" Path (Par):\n", attributes: [
            .font: bodyFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: bodyParagraph
        ]))
        attributedText.append(NSAttributedString(string: "HEAD \u{2192} HELD \u{2192} HELL \u{2192} TELL \u{2192} TALL \u{2192} TAIL\n", attributes: [
            .font: exampleFont,
            .foregroundColor: NSColor.systemOrange,
            .paragraphStyle: bodyParagraph
        ]))
        attributedText.append(NSAttributedString(string: "Score: 4 Points\nThe \"Shortcut\" Path (1 Under Par):\n", attributes: [
            .font: bodyFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: bodyParagraph
        ]))
        attributedText.append(NSAttributedString(string: "HEAD \u{2192} TEAD \u{2192} TEAL \u{2192} TEIL \u{2192} TAIL\n", attributes: [
            .font: exampleFont,
            .foregroundColor: NSColor.systemOrange,
            .paragraphStyle: bodyParagraph
        ]))
        attributedText.append(NSAttributedString(string: "Score: 5 Points (4 Base + 1 Bonus)\n", attributes: [
            .font: bodyFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: bodyParagraph
        ]))

        attributedText.append(NSAttributedString(string: "The Long Way Around\n", attributes: [
            .font: subheadingFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: subheadingParagraph
        ]))

        attributedText.append(NSAttributedString(string: "Puzzle: COLD \u{2192} WARM (Par 3)\nThe Path:\n", attributes: [
            .font: bodyFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: bodyParagraph
        ]))
        attributedText.append(NSAttributedString(string: "COLD \u{2192} COLE \u{2192} CORE \u{2192} WORE \u{2192} WORM \u{2192} WARM\n", attributes: [
            .font: exampleFont,
            .foregroundColor: NSColor.systemOrange,
            .paragraphStyle: bodyParagraph
        ]))

        // History
        attributedText.append(NSAttributedString(string: "History of the Game\n", attributes: [
            .font: headingFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: headingParagraph
        ]))

        attributedText.append(NSAttributedString(string: "Pale Fire\n", attributes: [
            .font: subheadingFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: subheadingParagraph
        ]))

        attributedText.append(NSAttributedString(string: "The name \"Word Golf\" comes from Vladimir Nabokov's 1962 novel ", attributes: [
            .font: bodyFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: bodyParagraph
        ]))
        attributedText.append(NSAttributedString(string: "Pale Fire", attributes: [
            .font: italicFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: bodyParagraph
        ]))
        attributedText.append(NSAttributedString(string: ". The narrator, Charles Kinbote, describes the game as a pastime of the poet John Shade:\n", attributes: [
            .font: bodyFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: bodyParagraph
        ]))

        attributedText.append(NSAttributedString(string: "\"Some of my records are: hate\u{2014}love in three, lass\u{2014}male in four, and live\u{2014}dead in five (with 'lend' in the middle).\"\n", attributes: [
            .font: italicFont,
            .foregroundColor: NSColor.secondaryLabelColor,
            .paragraphStyle: quoteParagraph
        ]))

        attributedText.append(NSAttributedString(string: "Lewis Carroll's Doublets\n", attributes: [
            .font: subheadingFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: subheadingParagraph
        ]))

        attributedText.append(NSAttributedString(string: "While inspired by Nabokov, the puzzle itself was invented by Lewis Carroll (Charles Dodgson) on Christmas Day, 1877. Originally called \"Word-links,\" he devised it for Julia and Ethel Arnold.\nCarroll published the first puzzles under the name \"Doublets\" in ", attributes: [
            .font: bodyFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: bodyParagraph
        ]))
        attributedText.append(NSAttributedString(string: "Vanity Fair", attributes: [
            .font: italicFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: bodyParagraph
        ]))
        attributedText.append(NSAttributedString(string: " magazine in 1879. The game became a sensation in Victorian England and has appeared under many names since, including Laddergrams, Paragrams, and Stepword.\nFor more on the history and mathematics of word ladders, visit ", attributes: [
            .font: bodyFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: bodyParagraph
        ]))
        attributedText.append(NSAttributedString(string: "Wikipedia", attributes: [
            .font: bodyFont,
            .foregroundColor: NSColor.linkColor,
            .link: URL(string: "https://en.wikipedia.org/wiki/Word_ladder")!,
            .paragraphStyle: bodyParagraph
        ]))
        attributedText.append(NSAttributedString(string: ".\n", attributes: [
            .font: bodyFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: bodyParagraph
        ]))

        // Credits
        attributedText.append(NSAttributedString(string: "Credits & Acknowledgments\n", attributes: [
            .font: headingFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: headingParagraph
        ]))

        attributedText.append(NSAttributedString(string: "Design Elements\n", attributes: [
            .font: subheadingFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: subheadingParagraph
        ]))

        attributedText.append(NSAttributedString(string: "The butterfly icon was inspired by Nabokov's invented species Vanessa incognita, which he sketched in a copy of Pale Fire inscribed to his wife Vera. Nabokov was a serious lepidopterist who discovered and named actual butterfly species during his lifetime.\nThe index card background evokes the kind of ruled index cards Nabokov famously used to write his novels, composing scenes out of order and rearranging them as needed.\n", attributes: [
            .font: bodyFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: bodyParagraph
        ]))

        attributedText.append(NSAttributedString(string: "Typography\n", attributes: [
            .font: subheadingFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: subheadingParagraph
        ]))

        attributedText.append(NSAttributedString(string: "The user interface uses ", attributes: [
            .font: bodyFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: bodyParagraph
        ]))
        attributedText.append(NSAttributedString(string: "ChicagoFLF", attributes: [
            .font: bodyFont,
            .foregroundColor: NSColor.linkColor,
            .link: URL(string: "https://fontlibrary.org/en/font/chicagoflf")!,
            .paragraphStyle: bodyParagraph
        ]))
        attributedText.append(NSAttributedString(string: ", a public domain recreation of the classic Macintosh Chicago bitmap font designed by Susan Kare. Puzzle words use American Typewriter.\n", attributes: [
            .font: bodyFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: bodyParagraph
        ]))

        textView.textStorage?.setAttributedString(attributedText)

        scrollView.documentView = textView
        window.contentView?.addSubview(scrollView)

        window.makeKeyAndOrderFront(nil)
    }
}

// MARK: - App Delegate
class AppDelegate: NSObject, NSApplicationDelegate {
    var helpWindow: NSWindow?
    var aboutWindow: NSWindow?
    // Index card aspect ratio: 2752:1536 = 1.79167
    private let aspectRatio: CGFloat = 2752.0 / 1536.0

    @objc func openWebsite() {
        if let url = URL(string: "https://www.bergmayer.net/wordgolf") {
            NSWorkspace.shared.open(url)
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Configure app appearance with slight delay to ensure SwiftUI has finished setup
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            if let window = NSApplication.shared.windows.first {
                window.titleVisibility = .hidden
                window.titlebarAppearsTransparent = true

                // Set fixed size (not resizable)
                let fixedWidth: CGFloat = 900
                let fixedHeight = fixedWidth / self.aspectRatio
                window.setContentSize(NSSize(width: fixedWidth, height: fixedHeight))

                // Remove resizable from style mask
                window.styleMask.remove(.resizable)
            }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return true
    }
}

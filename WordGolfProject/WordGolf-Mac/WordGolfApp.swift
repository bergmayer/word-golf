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
                .background(MainWindowConfigurator())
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
                    MacHelpWindows.showHelpWindow()
                }
            }

            // About menu in Application menu
            CommandGroup(replacing: .appInfo) {
                Button("About Word Golf") {
                    MacHelpWindows.showAboutWindow()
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
}

/// Configures the game window when its content is attached to that window.
/// This avoids selecting an arbitrary window after an assumed launch delay.
private struct MainWindowConfigurator: NSViewRepresentable {
    func makeNSView(context: Context) -> ConfiguringView { ConfiguringView() }

    func updateNSView(_ view: ConfiguringView, context: Context) {}

    final class ConfiguringView: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window else { return }

            // SwiftUI finishes its window setup on this run-loop turn.
            DispatchQueue.main.async { [weak window] in
                guard let window else { return }
                window.titleVisibility = .hidden
                window.titlebarAppearsTransparent = true
                let width: CGFloat = 900
                window.setContentSize(NSSize(width: width, height: width * 1536 / 2752))
                window.styleMask.remove(.resizable)
                window.standardWindowButton(.zoomButton)?.isEnabled = false
            }
        }
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    var helpWindow: NSWindow?
    var aboutWindow: NSWindow?

    @objc func openWebsite() {
        if let url = URL(string: "https://www.bergmayer.net/wordgolf") {
            NSWorkspace.shared.open(url)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return true
    }
}

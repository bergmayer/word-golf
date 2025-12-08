//
//  GameCenterManager.swift
//  WordGolfCore
//
//  Game Center integration for leaderboards and achievements
//
//  NOTE: Game Center is currently DISABLED pending App Store Connect setup.
//  See GAME_CENTER_SETUP.txt in the project root for instructions.
//

import Foundation
import GameKit

@MainActor
public class GameCenterManager: NSObject, ObservableObject {
    public static let shared = GameCenterManager()

    // Set to true once Game Center is configured in App Store Connect
    public static let isEnabled = false

    // Leaderboard ID - should match what's configured in App Store Connect
    public static let leaderboardID = "grp.wordgolf.highscore"

    @Published public var isAuthenticated = false
    @Published public var localPlayerName: String = ""

    private override init() {
        super.init()
    }

    // MARK: - Authentication

    /// Authenticate the local player with Game Center
    public func authenticate() {
        guard Self.isEnabled else {
            print("Game Center is disabled. See GAME_CENTER_SETUP.txt for setup instructions.")
            return
        }

        GKLocalPlayer.local.authenticateHandler = { [weak self] viewController, error in
            Task { @MainActor in
                if let error = error {
                    print("Game Center authentication error: \(error.localizedDescription)")
                    self?.isAuthenticated = false
                    return
                }

                if viewController != nil {
                    // Game Center wants to show a login view controller
                    // On iOS, this is handled automatically
                    // On macOS, we might need to present it manually
                    #if os(macOS)
                    // macOS handles this automatically through the system
                    #endif
                }

                self?.isAuthenticated = GKLocalPlayer.local.isAuthenticated
                if GKLocalPlayer.local.isAuthenticated {
                    self?.localPlayerName = GKLocalPlayer.local.displayName
                }
            }
        }
    }

    // MARK: - Leaderboard

    /// Submit a score to the Game Center leaderboard
    public func submitScore(_ score: Int) async {
        guard Self.isEnabled else { return }
        guard isAuthenticated else {
            print("Cannot submit score: not authenticated with Game Center")
            return
        }

        do {
            try await GKLeaderboard.submitScore(
                score,
                context: 0,
                player: GKLocalPlayer.local,
                leaderboardIDs: [Self.leaderboardID]
            )
            print("Score \(score) submitted to Game Center")
        } catch {
            print("Failed to submit score: \(error.localizedDescription)")
        }
    }

    /// Get the Game Center view controller for displaying leaderboards
    #if os(iOS)
    public func getGameCenterViewController() -> GKGameCenterViewController {
        let viewController = GKGameCenterViewController(leaderboardID: Self.leaderboardID, playerScope: .global, timeScope: .allTime)
        viewController.gameCenterDelegate = self
        return viewController
    }
    #endif

    #if os(macOS)
    public func showGameCenterDashboard() {
        guard Self.isEnabled else {
            print("Game Center is disabled. See GAME_CENTER_SETUP.txt for setup instructions.")
            return
        }
        guard isAuthenticated else {
            print("Cannot show Game Center: not authenticated")
            return
        }

        GKAccessPoint.shared.trigger(state: .leaderboards) { }
    }
    #endif
}

// MARK: - GKGameCenterControllerDelegate
extension GameCenterManager: @preconcurrency GKGameCenterControllerDelegate {
    public func gameCenterViewControllerDidFinish(_ gameCenterViewController: GKGameCenterViewController) {
        #if os(iOS)
        gameCenterViewController.dismiss(animated: true)
        #endif
    }
}

//
//  WordGolfCoreTests.swift
//  WordGolfCore
//

import Testing
@testable import WordGolfCore

@Test func testDifficultyLevel() {
    #expect(DifficultyLevel.four.rawValue == 4)
    #expect(DifficultyLevel.unlimited.displayName == "Unlimited")
    #expect(DifficultyLevel.three.displayName == "3 Swings")
}

@MainActor
@Test func testValidTransformation() {
    let game = GameModel(storage: nil)
    #expect(game.isValidTransformation(from: "head", to: "heal") == true)
    #expect(game.isValidTransformation(from: "head", to: "tail") == false)
    #expect(game.isValidTransformation(from: "cat", to: "bat") == true)
}

//
//  Colors.swift
//  WordGolfCore
//
//  Centralized color definitions for consistent theming across platforms
//

import SwiftUI

/// Shared color palette for Word Golf
/// These colors are used consistently across iOS and macOS
public enum WordGolfColors {
    // MARK: - Typewriter Theme Colors

    /// Dark brown used for primary text and UI elements
    public static let typewriterBrown = Color(red: 0.25, green: 0.2, blue: 0.15)

    /// Lighter brown for secondary text and borders
    public static let typewriterLight = Color(red: 0.4, green: 0.35, blue: 0.3)

    // MARK: - Wood Theme Colors

    /// Wood color for challenge boxes
    public static let wood = Color(red: 0.55, green: 0.4, blue: 0.25)

    /// Darker wood for borders
    public static let woodBorder = Color(red: 0.45, green: 0.3, blue: 0.15)

    /// Wood gradient top color
    public static let woodGradientTop = Color(red: 0.6, green: 0.45, blue: 0.3)

    /// Wood gradient bottom color
    public static let woodGradientBottom = Color(red: 0.5, green: 0.35, blue: 0.2)

    // MARK: - Ladder Colors

    /// Ladder brown for word chain rails
    public static let ladder = Color(red: 0.7, green: 0.45, blue: 0.2)

    // MARK: - Background Colors

    /// Index card background color
    public static let indexCard = Color(red: 0.95, green: 0.93, blue: 0.88)

    // MARK: - Hint Colors

    /// Hint text color (orange-brown)
    public static let hintText = Color(red: 0.6, green: 0.35, blue: 0.1)
}

//
//  Components_iOS.swift
//  WordGolf-iOS
//
//  Reusable UI components for iOS
//

import SwiftUI
import WordGolfCore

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
                WordGolfColors.indexCard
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
                .foregroundColor(WordGolfColors.typewriterBrown)
        }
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
                    .foregroundColor(WordGolfColors.typewriterBrown)
                    .frame(width: 80, height: 40)
                    .background(Color.white.opacity(0.9))
                    .cornerRadius(8)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(WordGolfColors.typewriterLight.opacity(0.5), lineWidth: 1)
                    )
            }
            .accessibilityLabel("Next-step hint, 1 point")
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
                                WordGolfColors.woodGradientTop,
                                WordGolfColors.woodGradientBottom
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(WordGolfColors.woodBorder, lineWidth: 2)
            )
            .shadow(color: .black.opacity(0.2), radius: 2, x: 1, y: 2)
    }
}


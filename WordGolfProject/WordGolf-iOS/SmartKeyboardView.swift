import SwiftUI
import WordGolfCore

/// Custom smart keyboard with divergence-based letter filtering
struct SmartKeyboardView: View {
    @Binding var currentInput: String
    let sourceWord: String
    let onSubmit: () -> Void

    private let keyboardRows: [[Character]] = [
        ["q", "w", "e", "r", "t", "y", "u", "i", "o", "p"],
        ["a", "s", "d", "f", "g", "h", "j", "k", "l"],
        ["z", "x", "c", "v", "b", "n", "m"]
    ]

    private var allowedLetters: Set<Character> {
        KeyboardLogic.allowedLetters(
            currentInput: currentInput,
            sourceWord: sourceWord
        )
    }

    var body: some View {
        VStack(spacing: 12) {
            ForEach(0..<keyboardRows.count, id: \.self) { rowIndex in
                HStack(spacing: 6) {
                    if rowIndex == 2 {
                        // Empty spacer for visual balance on bottom row
                        Spacer()
                    }

                    ForEach(keyboardRows[rowIndex], id: \.self) { letter in
                        KeyButton(
                            letter: letter,
                            isEnabled: allowedLetters.contains(letter),
                            onTap: { appendLetter(letter) }
                        )
                    }

                    if rowIndex == 2 {
                        // Backspace button on bottom row
                        BackspaceButton(onTap: deleteLast)
                        Spacer()
                    }
                }
            }

            // Submit button row
            HStack {
                Spacer()
                SubmitButton(
                    isEnabled: currentInput.count == 4,
                    onTap: onSubmit
                )
                Spacer()
            }
            .padding(.top, 4)
        }
        .padding(.horizontal, 3)
        .padding(.top, 10)
        .padding(.bottom, 4)
        .background(Color(red: 0.82, green: 0.82, blue: 0.84))
    }

    private func appendLetter(_ letter: Character) {
        guard currentInput.count < 4 else { return }
        currentInput.append(letter)
    }

    private func deleteLast() {
        guard !currentInput.isEmpty else { return }
        currentInput.removeLast()
    }
}

// MARK: - Key Button

private struct KeyButton: View {
    let letter: Character
    let isEnabled: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            Text(String(letter).uppercased())
                .font(.system(size: 22, weight: .regular))
                .foregroundColor(.black)
                .frame(minWidth: 32, maxWidth: .infinity)
                .frame(height: 42)
                .background(
                    RoundedRectangle(cornerRadius: 5)
                        .fill(Color.white)
                        .shadow(color: .black.opacity(0.3), radius: 0, x: 0, y: 1)
                )
                .opacity(isEnabled ? 1.0 : 0.3)
        }
        .disabled(!isEnabled)
    }
}

// MARK: - Backspace Button

private struct BackspaceButton: View {
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            Image(systemName: "delete.left.fill")
                .font(.system(size: 20, weight: .regular))
                .foregroundColor(.black)
                .frame(width: 42, height: 42)
                .background(
                    RoundedRectangle(cornerRadius: 5)
                        .fill(Color(red: 0.68, green: 0.70, blue: 0.73))
                        .shadow(color: .black.opacity(0.3), radius: 0, x: 0, y: 1)
                )
        }
    }
}

// MARK: - Submit Button

private struct SubmitButton: View {
    let isEnabled: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            Text("Submit")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.white)
                .padding(.horizontal, 32)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(isEnabled ? Color.blue : Color.blue.opacity(0.3))
                )
        }
        .disabled(!isEnabled)
    }
}

#Preview {
    SmartKeyboardView(
        currentInput: .constant("ca"),
        sourceWord: "cast",
        onSubmit: {}
    )
}

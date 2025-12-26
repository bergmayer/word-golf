import SwiftUI
import WordGolfCore
import GameController

/// Observes hardware keyboard connection state
class HardwareKeyboardObserver: ObservableObject {
    @Published var isHardwareKeyboardConnected: Bool = false

    init() {
        updateKeyboardState()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(keyboardDidConnect),
            name: .GCKeyboardDidConnect,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(keyboardDidDisconnect),
            name: .GCKeyboardDidDisconnect,
            object: nil
        )
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func keyboardDidConnect(_ notification: Notification) {
        DispatchQueue.main.async {
            self.isHardwareKeyboardConnected = true
        }
    }

    @objc private func keyboardDidDisconnect(_ notification: Notification) {
        DispatchQueue.main.async {
            self.updateKeyboardState()
        }
    }

    private func updateKeyboardState() {
        isHardwareKeyboardConnected = GCKeyboard.coalesced != nil
    }
}

/// Custom smart keyboard with divergence-based letter filtering
struct SmartKeyboardView: View {
    @Binding var currentInput: String
    let sourceWord: String
    let onSubmit: () -> Void
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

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

    private var isCompact: Bool {
        horizontalSizeClass == .compact
    }

    private var keySpacing: CGFloat {
        isCompact ? 6 : 8
    }

    private var rowSpacing: CGFloat {
        isCompact ? 12 : 14
    }

    var body: some View {
        GeometryReader { geometry in
            let maxKeyboardWidth: CGFloat = isCompact ? geometry.size.width : min(geometry.size.width * 0.7, 700)

            VStack(spacing: rowSpacing) {
                ForEach(0..<keyboardRows.count, id: \.self) { rowIndex in
                    HStack(spacing: keySpacing) {
                        if rowIndex == 2 {
                            Spacer()
                        }

                        ForEach(keyboardRows[rowIndex], id: \.self) { letter in
                            KeyButton(
                                letter: letter,
                                isEnabled: allowedLetters.contains(letter),
                                isCompact: isCompact,
                                onTap: { appendLetter(letter) }
                            )
                        }

                        if rowIndex == 2 {
                            BackspaceButton(isCompact: isCompact, onTap: deleteLast)
                            Spacer()
                        }
                    }
                }

                HStack {
                    Spacer()
                    SubmitButton(
                        isEnabled: currentInput.count == 4,
                        isCompact: isCompact,
                        onTap: onSubmit
                    )
                    Spacer()
                }
                .padding(.top, 4)
            }
            .frame(maxWidth: maxKeyboardWidth)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, isCompact ? 3 : 16)
            .padding(.top, 10)
            .padding(.bottom, isCompact ? 4 : 16)
        }
        .frame(height: isCompact ? 220 : 260)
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
    let isCompact: Bool
    let onTap: () -> Void

    private var fontSize: CGFloat { isCompact ? 22 : 26 }
    private var minWidth: CGFloat { isCompact ? 32 : 48 }
    private var height: CGFloat { isCompact ? 42 : 52 }

    var body: some View {
        Button(action: onTap) {
            Text(String(letter).uppercased())
                .font(.system(size: fontSize, weight: .regular))
                .foregroundColor(.black)
                .frame(minWidth: minWidth, maxWidth: .infinity)
                .frame(height: height)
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
    let isCompact: Bool
    let onTap: () -> Void

    private var fontSize: CGFloat { isCompact ? 20 : 24 }
    private var size: CGFloat { isCompact ? 42 : 52 }

    var body: some View {
        Button(action: onTap) {
            Image(systemName: "delete.left.fill")
                .font(.system(size: fontSize, weight: .regular))
                .foregroundColor(.black)
                .frame(width: size, height: size)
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
    let isCompact: Bool
    let onTap: () -> Void

    private var fontSize: CGFloat { isCompact ? 16 : 18 }
    private var horizontalPadding: CGFloat { isCompact ? 32 : 48 }
    private var verticalPadding: CGFloat { isCompact ? 12 : 16 }

    var body: some View {
        Button(action: onTap) {
            Text("Submit")
                .font(.system(size: fontSize, weight: .semibold))
                .foregroundColor(.white)
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, verticalPadding)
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

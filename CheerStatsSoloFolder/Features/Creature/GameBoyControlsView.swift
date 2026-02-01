import AudioToolbox
import SwiftUI
import UIKit

/// Direction for D-pad controls
enum DPadDirection {
    case up, down, left, right
}

/// Retro Game Boy-style controls with D-pad and A/B buttons
struct GameBoyControlsView: View {
    let onDPadPress: (DPadDirection) -> Void
    let onAPress: () -> Void
    let onBPress: () -> Void
    var aButtonDesc: String? = nil
    var bButtonDesc: String? = nil
    var aButtonLabel: String? = nil
    var bButtonLabel: String? = nil

    // Optimization: Hoist generators to parent to avoid 6 allocations (4 d-pad + 2 buttons)
    // Only 2 instances needed for the whole control set
    @State private var dpadFeedback = UIImpactFeedbackGenerator(style: .medium)
    @State private var buttonFeedback = UIImpactFeedbackGenerator(style: .heavy)

    var body: some View {
        HStack(spacing: 60) {
            // D-Pad
            DPadView(onPress: onDPadPress, feedbackGenerator: dpadFeedback)

            // A/B Buttons
            HStack(spacing: 20) {
                // B Button Group
                VStack(spacing: 4) {
                    GameBoyButton(
                        label: "B",
                        color: .gray,
                        accessibilityLabel: bButtonDesc,
                        shortcut: "b",
                        feedbackGenerator: buttonFeedback
                    ) {
                        onBPress()
                    }

                    if let label = bButtonLabel {
                        Text(label)
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(.white.opacity(0.6))
                            .accessibilityHidden(true)
                    }
                }

                // A Button Group (slightly higher)
                VStack(spacing: 4) {
                    GameBoyButton(
                        label: "A",
                        color: .green,
                        accessibilityLabel: aButtonDesc,
                        shortcut: "a",
                        feedbackGenerator: buttonFeedback
                    ) {
                        onAPress()
                    }

                    if let label = aButtonLabel {
                        Text(label)
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(.white.opacity(0.6))
                            .accessibilityHidden(true)
                    }
                }
                .offset(y: -20)
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(white: 0.15))
                .shadow(color: .black.opacity(0.5), radius: 10, y: 5)
        )
        .onAppear {
            dpadFeedback.prepare()
            buttonFeedback.prepare()
        }
    }
}

// MARK: - D-Pad
struct DPadView: View {
    let onPress: (DPadDirection) -> Void
    let feedbackGenerator: UIImpactFeedbackGenerator

    private let buttonSize: CGFloat = 40
    private let centerSize: CGFloat = 30

    var body: some View {
        ZStack {
            // Background cross shape
            VStack(spacing: 0) {
                DPadArrowButton(direction: .up, size: buttonSize, feedbackGenerator: feedbackGenerator) {
                    onPress(.up)
                }

                HStack(spacing: 0) {
                    DPadArrowButton(direction: .left, size: buttonSize, feedbackGenerator: feedbackGenerator) {
                        onPress(.left)
                    }

                    // Center
                    Rectangle()
                        .fill(Color(white: 0.25))
                        .frame(width: centerSize, height: centerSize)

                    DPadArrowButton(direction: .right, size: buttonSize, feedbackGenerator: feedbackGenerator) {
                        onPress(.right)
                    }
                }

                DPadArrowButton(direction: .down, size: buttonSize, feedbackGenerator: feedbackGenerator) {
                    onPress(.down)
                }
            }
        }
    }
}

struct DPadArrowButton: View {
    let direction: DPadDirection
    let size: CGFloat
    let feedbackGenerator: UIImpactFeedbackGenerator
    let action: () -> Void

    // Optimization: Removed redundant @State isPressed and binding to Style.
    // DPadButtonStyle now handles visual state directly via configuration.isPressed.

    private var rotation: Double {
        switch direction {
        case .up: return 0
        case .right: return 90
        case .down: return 180
        case .left: return 270
        }
    }

    private var frameSize: CGSize {
        switch direction {
        case .up, .down:
            return CGSize(width: 30, height: size)
        case .left, .right:
            return CGSize(width: size, height: 30)
        }
    }

    var body: some View {
        Button(action: {
            triggerHaptic()
            action()
        }) {
            ZStack {
                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(white: 0.35),
                                Color(white: 0.2),
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: frameSize.width, height: frameSize.height)

                // Arrow indicator
                Image(systemName: "chevron.up")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white.opacity(0.6))
                    .rotationEffect(.degrees(rotation))
            }
        }
        .accessibilityLabel(directionDescription)
        .keyboardShortcut(shortcut, modifiers: [])
        .buttonStyle(DPadButtonStyle())
    }

    private var shortcut: KeyEquivalent {
        switch direction {
        case .up: return .upArrow
        case .down: return .downArrow
        case .left: return .leftArrow
        case .right: return .rightArrow
        }
    }

    private var directionDescription: String {
        switch direction {
        case .up: return "Up"
        case .down: return "Down"
        case .left: return "Left"
        case .right: return "Right"
        }
    }

    private func triggerHaptic() {
        feedbackGenerator.impactOccurred()
        AudioServicesPlaySystemSound(1104)
        feedbackGenerator.prepare()
    }
}

struct DPadButtonStyle: ButtonStyle {
    // Optimization: Removed unused @Binding

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .brightness(configuration.isPressed ? -0.1 : 0)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

// MARK: - Game Boy A/B Button
struct GameBoyButton: View {
    let label: String
    let color: Color
    var accessibilityLabel: String? = nil
    var shortcut: KeyEquivalent? = nil
    let feedbackGenerator: UIImpactFeedbackGenerator
    let action: () -> Void

    @State private var isPressed = false
    // Optimization: Using shared generator from parent

    private let buttonSize: CGFloat = 50

    var body: some View {
        buttonContent
    }

    @ViewBuilder
    private var buttonContent: some View {
        Button(action: {
            triggerHaptic()
            action()
        }) {
            ZStack {
                // Shadow/depth
                Circle()
                    .fill(Color.black.opacity(0.5))
                    .frame(width: buttonSize, height: buttonSize)
                    .offset(y: isPressed ? 0 : 3)

                // Button face
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [
                                color.opacity(0.8),
                                color,
                                color.opacity(0.6),
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: buttonSize, height: buttonSize)
                    .overlay(
                        Circle()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [.white.opacity(0.4), .black.opacity(0.2)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 2
                            )
                    )
                    .offset(y: isPressed ? 3 : 0)

                // Label
                Text(label)
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .shadow(radius: 1)
                    .offset(y: isPressed ? 3 : 0)
            }
        }
        .accessibilityLabel(accessibilityLabel ?? label)
        .buttonStyle(GameBoyButtonStyle(isPressed: $isPressed))
    }

    private func triggerHaptic() {
        feedbackGenerator.impactOccurred()
        AudioServicesPlaySystemSound(1104)
        feedbackGenerator.prepare()
    }
}

struct GameBoyButtonStyle: ButtonStyle {
    @Binding var isPressed: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .onChange(of: configuration.isPressed) { newValue in
                withAnimation(.spring(response: 0.1, dampingFraction: 0.6)) {
                    isPressed = newValue
                }
            }
    }
}

// MARK: - Preview
#Preview {
    ZStack {
        Color.black.ignoresSafeArea()

        GameBoyControlsView(
            onDPadPress: { direction in
                print("D-Pad: \(direction)")
            },
            onAPress: {
                print("A pressed")
            },
            onBPress: {
                print("B pressed")
            }
        )
    }
}

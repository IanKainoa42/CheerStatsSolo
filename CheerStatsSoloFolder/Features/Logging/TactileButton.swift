import AudioToolbox
import SwiftUI

#if canImport(UIKit)
    import UIKit
#elseif canImport(AppKit)
    import AppKit
#endif

struct TactileButton: View {
    let title: String
    let icon: String  // System Image Name
    let color: Color
    var accessibilityHint: String? = nil
    let action: () -> Void

    // Physical properties
    private let cornerRadius: CGFloat = 16
    private let depth: CGFloat = 6

    #if canImport(UIKit)
    // Optimize latency by keeping the generator ready
    private static let feedbackGenerator = UIImpactFeedbackGenerator(style: .heavy)
    #endif

    var body: some View {
        Button(action: {
            triggerHapticsAndSound()
            action()
        }) {
            HStack {
                Image(systemName: icon)
                    .font(.system(size: 24, weight: .bold))
                    .accessibilityHidden(true)
                Text(title)
                    .font(.system(size: 20, weight: .bold, design: .rounded))
            }
        }
        .buttonStyle(TactileButtonStyle(color: color, depth: depth, cornerRadius: cornerRadius))
        .accessibilityHint(accessibilityHint ?? "")
        .onAppear {
            #if canImport(UIKit)
            Self.feedbackGenerator.prepare()
            #endif
        }
    }

    private func triggerHapticsAndSound() {
        // Haptics
        #if canImport(UIKit)
            Self.feedbackGenerator.impactOccurred()
            // Keep it prepared for rapid repetitive taps
            Self.feedbackGenerator.prepare()
        #elseif canImport(AppKit)
            NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .default)
        #endif

        // Sound: System click (Sound ID 1104 is standard UI click)
        AudioServicesPlaySystemSound(1104)
    }
}

// Custom ButtonStyle to track press state accurately and efficiently
struct TactileButtonStyle: ButtonStyle {
    let color: Color
    let depth: CGFloat
    let cornerRadius: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        let isPressed = configuration.isPressed

        configuration.label
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
            .foregroundColor(.white)
            .background(
                ZStack {
                    // 1. Base Layer (Shadow/Depth)
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .fill(Color(white: 0.15))
                        .shadow(color: .black.opacity(0.5), radius: 4, x: 0, y: 4)
                        .offset(y: isPressed ? 0 : depth)

                    // 2. Button Face (Metallic Gradient)
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(white: 0.40),  // Highlight
                                    Color(white: 0.25),  // Body
                                    Color(white: 0.15),  // Shadow
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .overlay(
                            // 3. Brushed Metal Texture (Noise simulation via stroke/overlay)
                            RoundedRectangle(cornerRadius: cornerRadius)
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [.white.opacity(0.5), .black.opacity(0.5)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    ),
                                    lineWidth: 1
                                )
                        )
                        .overlay(
                            // 4. Color Indicator (The "Neon Strip")
                            HStack {
                                Spacer()
                                Capsule()
                                    .fill(color)
                                    .frame(width: 8, height: 24)
                                    .shadow(color: color, radius: 4)  // Neon glow
                                Spacer().frame(width: 12)
                            }
                        )
                }
            )
            .offset(y: isPressed ? depth : 0)  // Move down when pressed
        }
        .buttonStyle(TactileButtonStyle(isPressed: $isPressed))
        .accessibilityHint(accessibilityHint ?? "")
        .onAppear {
            #if canImport(UIKit)
            Self.feedbackGenerator.prepare()
            #endif
        }
    }

    private func triggerHapticsAndSound() {
        // Haptics
        #if canImport(UIKit)
            Self.feedbackGenerator.impactOccurred()
            // Keep it prepared for rapid repetitive taps
            Self.feedbackGenerator.prepare()
        #elseif canImport(AppKit)
            NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .default)
        #endif

        // Sound: System click (Sound ID 1104 is standard UI click)
        DispatchQueue.global(qos: .userInitiated).async {
            AudioServicesPlaySystemSound(1104)
        }
    }
}

// Custom ButtonStyle to track press state accurately
struct TactileButtonStyle: ButtonStyle {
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

// Usage Preview
struct TactileButton_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: 30) {
            TactileButton(title: "HIT", icon: "checkmark", color: .green) {}
            TactileButton(title: "DROP", icon: "xmark", color: .red) {}
        }
        .padding()
        #if canImport(UIKit)
            .background(Color(UIColor.systemGroupedBackground))
        #endif
    }
}

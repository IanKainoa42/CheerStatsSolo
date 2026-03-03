import AudioToolbox
import SwiftUI
import UIKit

struct OnboardingView: View {
    @AppStorage("hasSeenOnboarding") var hasSeenOnboarding: Bool = false
    @State private var currentPage = 0

    // Optimization: Store generators to reduce latency
    private static let feedbackGenerator = UIImpactFeedbackGenerator(style: .medium)
    private static let successGenerator = UINotificationFeedbackGenerator()

    private var isLastPage: Bool {
        currentPage == pages.count - 1
    }

    let pages = [
        OnboardingPageData(
            title: "INITIALIZE HABITAT",
            description: "Booting up Companion Protocol...\nNeural Link Established.\nYour new companion awaits.",
            imageName: "creature_stage0_neutral",
            color: .blue,
            isSystemImage: false,
            accessibilityLabel: "Creature in egg stage"
        ),
        OnboardingPageData(
            title: "SYMBIOSIS PROTOCOL",
            description: "Feeds on **Consistency**.\n**Success** strengthens the bond.\n**Anything else** breaks the chain.",
            imageName: "creature_stage2_happy",
            color: .green,
            isSystemImage: false,
            accessibilityLabel: "Happy creature"
        ),
        OnboardingPageData(
            title: "EVOLUTIONARY GROWTH",
            description: "Unlocks forms at **3, 5, 10, 20, 50**.\n**Perfect Execution** keeps it Happy.",
            imageName: "creature_stage5_happy",
            color: .pink,
            isSystemImage: false,
            additionalImages: [
                "creature_stage0_happy",
                "creature_stage1_happy",
                "creature_stage2_happy",
                "creature_stage3_happy",
                "creature_stage4_happy",
                "creature_stage5_happy"
            ],
            accessibilityLabel: "Fully evolved happy creature"
        ),
        OnboardingPageData(
            title: "MANUAL CONTROLS",
            description: "Guide with **D-Pad**.\nTap Companion or **'A'** to **Log**.\n**'B'** for **Stats**.",
            imageName: "gamecontroller.fill",
            color: .purple,
            isSystemImage: true,
            showControls: true,
            accessibilityLabel: "Game Boy style controls"
        ),
        OnboardingPageData(
            title: "MISSION BRIEFING",
            description: "Final Step: **Establish Directive**.\nOne Task. One Focus. Infinite Potential.\n**Data stays private.**",
            imageName: "target",
            color: .red,
            isSystemImage: true,
            accessibilityLabel: "Begin Mission Button"
        )
    ]

    var body: some View {
        ZStack {
            // Retro/Space Background
            SpaceBackgroundView()

            VStack {
                // Pages
                TabView(selection: $currentPage) {
                    ForEach(0..<pages.count, id: \.self) { index in
                        OnboardingPageView(page: pages[index])
                            .tag(index)
                    }
                }
                .tabViewStyle(PageTabViewStyle(indexDisplayMode: .always))
                .indexViewStyle(PageIndexViewStyle(backgroundDisplayMode: .always))

                // Navigation Button
                OnboardingNavigationButton(
                    isLastPage: isLastPage,
                    color: pages[currentPage].color,
                    action: {
                        if !isLastPage {
                            triggerHaptic()
                            withAnimation {
                                currentPage += 1
                            }
                        } else {
                            triggerSuccessHaptic()
                            completeOnboarding()
                        }
                    }
                )
                .padding(.bottom, 20)
            }
        }
        .preferredColorScheme(.dark) // Force dark mode for onboarding
        .onAppear {
            Self.feedbackGenerator.prepare()
            Self.successGenerator.prepare()
        }
    }

    private func completeOnboarding() {
        withAnimation {
            hasSeenOnboarding = true
        }
    }

    private func triggerHaptic() {
        Self.feedbackGenerator.impactOccurred()
        Self.feedbackGenerator.prepare() // Prepare for next tap
    }

    private func triggerSuccessHaptic() {
        Self.successGenerator.notificationOccurred(.success)
    }
}

struct OnboardingNavigationButton: View {
    let isLastPage: Bool
    let color: Color
    let action: () -> Void
    @State private var isPulsing = false

    // Physical properties
    private let cornerRadius: CGFloat = 16
    private let depth: CGFloat = 6

    var body: some View {
        Button(action: {
            DispatchQueue.global(qos: .userInitiated).async {
                AudioServicesPlaySystemSound(1104)
            }
            action()
        }) {
            HStack {
                Text(isLastPage ? "INITIALIZE SYSTEM" : "NEXT")
                    .fontWeight(.bold)
                Image(systemName: isLastPage ? "checkmark.shield.fill" : "arrow.right")
                    .fontWeight(.bold)
            }
            .font(.system(.headline, design: .monospaced))
        }
        .buttonStyle(OnboardingButtonStyle(color: color, depth: depth, cornerRadius: cornerRadius))
        .scaleEffect(isLastPage && isPulsing ? 1.05 : 1.0)
        .accessibilityLabel(isLastPage ? "Initialize System" : "Next Step")
        .accessibilityHint(isLastPage ? "Completes setup and starts mission assignment" : "Proceeds to the next onboarding screen")
        .onAppear {
            if isLastPage {
                withAnimation(
                    .easeInOut(duration: 1.0)
                    .repeatForever(autoreverses: true)
                ) {
                    isPulsing = true
                }
            }
        }
        .onChange(of: isLastPage) { isLast in
            if isLast {
                withAnimation(
                    .easeInOut(duration: 1.0)
                    .repeatForever(autoreverses: true)
                ) {
                    isPulsing = true
                }
            } else {
                withAnimation {
                    isPulsing = false
                }
            }
        }
    }
}

// Custom button style for retro feel - Optimized to prevent layout cycles
struct OnboardingButtonStyle: ButtonStyle {
    let color: Color
    let depth: CGFloat
    let cornerRadius: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        let isPressed = configuration.isPressed

        configuration.label
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding()
            .background(
                ZStack {
                    // 1. Base Layer (Shadow/Depth)
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .fill(Color(white: 0.15))
                        .shadow(color: .black.opacity(0.5), radius: 4, x: 0, y: 4)
                        .offset(y: isPressed ? 0 : depth)

                    // 2. Button Face (Gradient)
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .fill(
                            LinearGradient(
                                gradient: Gradient(colors: [color, color.opacity(0.6)]),
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: cornerRadius)
                                .stroke(Color.white.opacity(0.3), lineWidth: 1)
                        )
                }
                .drawingGroup() // OPTIMIZATION: Cache background rendering
            )
            .offset(y: isPressed ? depth : 0) // Move down when pressed
            .shadow(color: color.opacity(0.5), radius: 8, x: 0, y: 4)
            .padding(.horizontal)
            .animation(.spring(response: 0.1, dampingFraction: 0.6), value: isPressed)
    }
}

struct OnboardingPageData {
    let title: String
    let description: String
    let imageName: String
    let color: Color
    var isSystemImage: Bool = true
    var showControls: Bool = false
    var additionalImages: [String]? = nil
    var accessibilityLabel: String? = nil
}

struct OnboardingPageView: View {
    let page: OnboardingPageData
    @State private var isAnimating = false
    @State private var currentImageIndex = 0
    @State private var showText = false

    // Preview state for interactive controls
    @State private var previewGlowColor: Color? = nil
    @State private var previewGlowScale: CGFloat = 1.0
    @State private var previewOffset: CGSize = .zero
    @State private var previewActionText: String? = nil

    // Interactive Demo State
    @State private var demoCreatureOffset: CGSize = .zero
    @State private var demoCreatureJump: CGFloat = 0

    var body: some View {
        VStack(spacing: 30) {
            Spacer()

            if page.showControls {
                // Game Boy Controls Preview
                ZStack {
                    // Subtle Glow
                    Circle()
                        .fill((previewGlowColor ?? page.color).opacity(0.2))
                        .frame(width: 250, height: 250)
                        .blur(radius: 20)
                        .scaleEffect(previewGlowScale)
                        .offset(previewOffset)

                    // Ring
                    Circle()
                        .stroke((previewGlowColor ?? page.color).opacity(0.5), lineWidth: 2)
                        .frame(width: 200, height: 200)
                        .scaleEffect(previewGlowScale)
                        .offset(previewOffset)

                    // Action Text Overlay
                    if let actionText = previewActionText {
                        Text(actionText)
                            .font(.system(.headline, design: .monospaced))
                            .foregroundColor(.white)
                            .padding(8)
                            .background(Color.black.opacity(0.8))
                            .cornerRadius(8)
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(Color.white.opacity(0.3), lineWidth: 1)
                            )
                            .offset(y: -130)
                            .transition(.scale.combined(with: .opacity))
                            .zIndex(1)
                    }

                    // Creature Preview (Interactive)
                    Image("creature_stage0_neutral")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 80, height: 80)
                        .offset(y: -60)
                        .offset(previewOffset)
                        .scaleEffect(previewGlowScale)
                        .shadow(color: (previewGlowColor ?? page.color).opacity(0.5), radius: 10)
                        .accessibilityHidden(true)

                    GameBoyControlsView(
                        onDPadPress: { direction in
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                                switch direction {
                                case .up: previewOffset.height -= 15
                                case .down: previewOffset.height += 15
                                case .left: previewOffset.width -= 15
                                case .right: previewOffset.width += 15
                                }
                            }
                            // Reset
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                                    previewOffset = .zero
                                }
                            }
                        },
                        onAPress: {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                                previewGlowColor = .green
                                previewGlowScale = 1.2
                                previewActionText = "LOG MODE"
                            }

                            // Reset Glow fast
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                withAnimation {
                                    previewGlowColor = nil
                                    previewGlowScale = 1.0
                                }
                            }

                            // Reset Text slower
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                                withAnimation {
                                    previewActionText = nil
                                }
                            }
                        },
                        onBPress: {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                                previewGlowColor = .blue // Dashboard color
                                previewGlowScale = 1.2
                                previewActionText = "STATS MODE"
                            }

                            // Reset Glow fast
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                withAnimation {
                                    previewGlowColor = nil
                                    previewGlowScale = 1.0
                                }
                            }

                            // Reset Text slower
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                                withAnimation {
                                    previewActionText = nil
                                }
                            }
                        },
                        aButtonDesc: "Preview Log Button",
                        bButtonDesc: "Preview Stats Button",
                        aButtonLabel: "LOG",
                        bButtonLabel: "STATS"
                    )
                    .scaleEffect(0.7)
                    .offset(y: 60)
                }
                .padding(.bottom, 20)
                .accessibilityLabel("Interactive Controls Preview")
                .accessibilityHint("Try the buttons to see how they work.")
            } else {
                // Icon with glowing circle background
                ZStack {
                    // Glow
                    Circle()
                        .fill(page.color.opacity(0.2)) // Increased opacity for dark mode
                        .frame(width: 200, height: 200)
                        .shadow(color: page.color.opacity(0.3), radius: 10, x: 0, y: 5)
                        .scaleEffect(isAnimating ? 1.05 : 1.0) // Gentle pulse

                    // Ring
                    Circle()
                        .stroke(page.color.opacity(0.5), lineWidth: 2)
                        .frame(width: 200, height: 200)

                    // Image
                    if page.isSystemImage {
                        Image(systemName: page.imageName)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 90, height: 90)
                            .foregroundColor(page.color)
                            .shadow(color: page.color.opacity(0.8), radius: 10)
                            .scaleEffect(isAnimating ? 1.1 : 1.0)
                    } else {
                        let imageName = page.additionalImages?[currentImageIndex] ?? page.imageName
                        Image(imageName)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 120, height: 120)
                            .shadow(color: page.color.opacity(0.5), radius: 10)
                            .scaleEffect(isAnimating ? 1.05 : 1.0)
                            .offset(y: isAnimating ? -10 : 0)
                            .id(imageName) // Force redraw for transition if needed, though mostly just sprite change
                            .animation(.easeInOut(duration: 0.3), value: currentImageIndex)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(page.accessibilityLabel ?? "Onboarding Image")
                .padding(.bottom, 20)
            }

            if showText {
                VStack(spacing: 30) {
                    // Title
                    Text(page.title)
                        .font(.system(size: 28, weight: .black, design: .monospaced))
                        .multilineTextAlignment(.center)
                        .foregroundColor(.white)
                        .padding(.horizontal)
                        .foregroundColor(.white)
                        .shadow(color: page.color.opacity(0.5), radius: 5)
                        .accessibilityAddTraits(.isHeader)

                    // Markdown-enabled text description
                    Text(.init(page.description))
                        .font(.body)
                        .multilineTextAlignment(.center)
                        .foregroundColor(.white.opacity(0.8))
                        .padding(.horizontal, 40)
                        .lineSpacing(6)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            } else {
                // Placeholder to keep spacing
                VStack(spacing: 30) {
                    Text(page.title).hidden()
                    Text(page.description).hidden()
                }
            }

            Spacer()
        }
        .onAppear {
            // Text Animation
            withAnimation(.easeOut(duration: 0.8).delay(0.2)) {
                showText = true
            }

            // OPTIMIZATION: Consolidated animations to prevent conflict and glitches
            withAnimation(
                .easeInOut(duration: 2.5)
                .repeatForever(autoreverses: true)
            ) {
                isAnimating = true
            }
        }
        .onDisappear {
            // Stop animation when page is not visible to save resources
            isAnimating = false
            showText = false // Reset for next appear
            currentImageIndex = 0
        }
        // Use task for better lifecycle management than Timer
        .task {
            // Image Cycling for Evolution
            if let images = page.additionalImages, !images.isEmpty {
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 1_500_000_000) // 1.5 seconds
                    if Task.isCancelled { break }
                    withAnimation {
                        currentImageIndex = (currentImageIndex + 1) % images.count
                    }
                }
            }
        }
    }
}

struct OnboardingView_Previews: PreviewProvider {
    static var previews: some View {
        OnboardingView()
            .preferredColorScheme(.dark)
    }
}

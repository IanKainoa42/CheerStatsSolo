import SwiftUI

/// Data model for stable star particle positions
private struct StarParticle: Identifiable {
    let id: Int
    let xRatio: CGFloat
    let yRatio: CGFloat
    let size: CGFloat
    let opacity: Double
}

/// A shared, optimized starfield background view
struct StarfieldBackgroundView: View {
    let showGround: Bool

    // Pre-generated stable star positions
    // Using a static property ensures they are computed once and reused
    private static let stars: [StarParticle] = {
        let maxDouble = Double(UInt64.max)
        return (0..<40).map { i in
            // Use a simple LCG for deterministic pseudo-random numbers
            // Seed based on index to ensure stability across launches without using deprecated drand48
            var state = UInt64(i * 12345 + 1)

            func nextDouble() -> Double {
                state = state &* 6364136223846793005 &+ 1442695040888963407
                return Double(state) / maxDouble
            }

            return StarParticle(
                id: i,
                xRatio: CGFloat(nextDouble()),
                yRatio: CGFloat(nextDouble()),
                size: CGFloat(1 + nextDouble() * 2),
                opacity: 0.3 + nextDouble() * 0.4
            )
        }
    }()

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Deep Space Background
                LinearGradient(
                    colors: [
                        Color(red: 0.05, green: 0.1, blue: 0.15),
                        Color(red: 0.1, green: 0.15, blue: 0.2),
                        Color(red: 0.05, green: 0.08, blue: 0.12),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )

                // Optional Ground Texture (for Creature Habitat)
                if showGround {
                    VStack {
                        Spacer()
                        Rectangle()
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color(red: 0.15, green: 0.2, blue: 0.15),
                                        Color(red: 0.1, green: 0.15, blue: 0.1),
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(height: geometry.size.height * 0.3)
                    }
                }

                // Stars / ambient particles
                ForEach(Self.stars) { star in
                    Circle()
                        .fill(Color.white.opacity(star.opacity))
                        .frame(width: star.size)
                        .position(
                            x: star.xRatio * geometry.size.width,
                            y: star.yRatio * (showGround ? geometry.size.height * 0.6 : geometry.size.height)
                        )
                }
            }
            .drawingGroup() // OPTIMIZATION: Rasterize static background to offscreen buffer
        }
        .ignoresSafeArea()
    }
}

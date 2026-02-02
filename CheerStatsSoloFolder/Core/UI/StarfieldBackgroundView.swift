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
    private static let stars: [StarParticle] = (0..<40).map { i in
        // Use deterministic seed based on index for stable positions across app launches
        srand48(i * 12345)
        return StarParticle(
            id: i,
            xRatio: CGFloat(drand48()),
            yRatio: CGFloat(drand48()),
            size: CGFloat(1 + drand48() * 2),
            opacity: 0.3 + drand48() * 0.4
        )
    }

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

import SwiftUI

/// Data model for stable star particle positions
private struct StarParticle: Identifiable {
    let id: Int
    let xRatio: CGFloat
    let yRatio: CGFloat
    let size: CGFloat
    let opacity: Double
}

struct StarfieldView: View {
    // Pre-generated stable star positions
    // Using 20 stars as per original design
    private static let stars: [StarParticle] = {
        let maxDouble = Double(UInt64.max)
        return (0..<20).map { i in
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
        GeometryReader { proxy in
            ForEach(Self.stars) { star in
                Circle()
                    .fill(Color.white.opacity(star.opacity))
                    .frame(width: star.size)
                    .position(
                        x: star.xRatio * proxy.size.width,
                        y: star.yRatio * proxy.size.height
                    )
            }
        }
        // Removed .drawingGroup() as it is unnecessary for 20 static circles
        // and can cause double rasterization overhead when used in other rasterized views.
        .allowsHitTesting(false) // Background should not capture touches
        .accessibilityHidden(true)
    }
}

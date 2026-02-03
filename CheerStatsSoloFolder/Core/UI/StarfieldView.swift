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
    private static let stars: [StarParticle] = (0..<20).map { i in
        // Use deterministic seed based on index for stable positions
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

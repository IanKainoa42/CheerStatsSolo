import SwiftUI
import Foundation

/// Data model for stable star particle positions
struct StarParticle: Identifiable {
    let id: Int
    let xRatio: CGFloat
    let yRatio: CGFloat
    let size: CGFloat
    let opacity: Double
}

/// A static starfield view optimized for performance using drawingGroup and stable seeds
struct StarfieldView: View {
    // Pre-generated stable star positions
    // Using deterministic seed ensures stars don't jump around on state changes
    private static let stars: [StarParticle] = (0..<20).map { i in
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
            ForEach(Self.stars) { star in
                Circle()
                    .fill(Color.white.opacity(star.opacity))
                    .frame(width: star.size)
                    .position(
                        x: star.xRatio * geometry.size.width,
                        y: star.yRatio * geometry.size.height
                    )
            }
        }
        .drawingGroup() // OPTIMIZATION: Rasterize static starfield
    }
}

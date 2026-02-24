import SwiftUI

/// A retro/space background with starfield animation.
/// Rasterized into a single Metal texture for performance.
struct SpaceBackgroundView: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.05, green: 0.1, blue: 0.15),
                    Color(red: 0.1, green: 0.15, blue: 0.2),
                    Color(red: 0.05, green: 0.08, blue: 0.12),
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            StarfieldView()
        }
        .ignoresSafeArea()
        .drawingGroup()
    }
}

#Preview {
    SpaceBackgroundView()
}

import SwiftUI

struct NeonTallyView: View {
    let skillName: String
    let attempts: Int
    let hits: Int
    let streak: Int

    var body: some View {
        VStack(spacing: 12) {
            // Header
            Text(skillName)
                .font(.system(.headline, design: .monospaced))
                .foregroundColor(.white.opacity(0.8))
                .shadow(color: .white.opacity(0.5), radius: 2)

            HStack(spacing: 20) {
                // Total Attempts
                TallyColumn(
                    title: "ATTEMPTS",
                    value: attempts,
                    color: .blue
                )

                // Hits
                TallyColumn(
                    title: "HITS",
                    value: hits,
                    color: .green
                )

                // Streak
                TallyColumn(
                    title: "STREAK",
                    value: streak,
                    color: .orange
                )
            }
        }
        .padding(20)
        .background(
            ZStack {
                // Dark industrial background
                Color(red: 0.1, green: 0.1, blue: 0.12)

                // Subtle grid pattern
                GridPattern()
                    .stroke(Color.white.opacity(0.05), lineWidth: 1)
            }
        )
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(
                    LinearGradient(
                        colors: [.gray.opacity(0.5), .gray.opacity(0.2)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .shadow(color: .black.opacity(0.5), radius: 10, x: 0, y: 5)
    }
}

private struct TallyColumn: View {
    let title: String
    let value: Int
    let color: Color

    var body: some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundColor(color.opacity(0.8))

            Text("\(value)")
                .font(.system(size: 32, weight: .black, design: .monospaced))
                .foregroundColor(color)
                // Neon Glow Effect
                .shadow(color: color.opacity(0.8), radius: 8)
                .shadow(color: color.opacity(0.4), radius: 15)
                .contentTransition(.numericText(countsDown: false))
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title): \(value)")
        .drawingGroup() // OPTIMIZATION: Rasterize complex shadows to Metal
    }
}

// Simple grid pattern for background
private struct GridPattern: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let step: CGFloat = 20

        for x in stride(from: 0, to: rect.width, by: step) {
            path.move(to: CGPoint(x: x, y: 0))
            path.addLine(to: CGPoint(x: x, y: rect.height))
        }

        for y in stride(from: 0, to: rect.height, by: step) {
            path.move(to: CGPoint(x: 0, y: y))
            path.addLine(to: CGPoint(x: rect.width, y: y))
        }

        return path
    }
}

struct NeonTallyView_Previews: PreviewProvider {
    static var previews: some View {
        NeonTallyView(
            skillName: "Standing Tuck",
            attempts: 142,
            hits: 126,
            streak: 12
        )
        .padding()
        .preferredColorScheme(.dark)
    }
}

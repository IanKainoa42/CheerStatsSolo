import CoreData
import SwiftUI

// MARK: - Creature Card View (Yu-Gi-Oh! / Pokemon Style)

struct CreatureCardView: View {
    @ObservedObject var skill: Skill
    @State private var showingStatsEditor = false
    @State private var selectedStatType: String? = nil
    @State private var shimmerOffset: CGFloat = -200

    private var state: CreatureState {
        CreatureState.calculate(from: skill)
    }

    private var stats: [(label: String, icon: String, count: Int, color: Color)] {
        let attempts = (skill.attempts?.allObjects as? [Attempt]) ?? []
        return [
            (
                "Hits", "checkmark.circle.fill", attempts.filter { $0.outcome == "Hit" }.count,
                .green
            ),
            (
                "Bobbles", "exclamationmark.triangle.fill",
                attempts.filter { $0.outcome == "Bobble" }.count, .yellow
            ),
            ("No-Throws", "nosign", attempts.filter { $0.outcome == "No-Throw" }.count, .gray),
            (
                "Athlete Falls", "figure.fall",
                attempts.filter { $0.outcome == "Athlete Fall" }.count, .orange
            ),
            (
                "Building Falls", "building.2.fill",
                attempts.filter { $0.outcome == "Building Fall" }.count, .red
            ),
        ]
    }

    var body: some View {
        VStack(spacing: 0) {
            // --- CARD HEADER ---
            cardHeader

            // --- CREATURE DISPLAY ---
            creatureDisplay
                .frame(height: 140)

            // --- STATS GRID ---
            statsGrid
                .padding(.horizontal, 12)
                .padding(.vertical, 8)

            // --- CARD FOOTER ---
            cardFooter
        }
        .background(cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(
                    LinearGradient(
                        colors: [
                            Color.yellow.opacity(0.8),
                            Color.orange.opacity(0.6),
                            Color.yellow.opacity(0.4),
                            Color.white.opacity(0.3),
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 3
                )
        )
        .overlay(shimmerOverlay)
        .shadow(color: .black.opacity(0.4), radius: 8, x: 0, y: 4)
        .sheet(isPresented: $showingStatsEditor) {
            if let statType = selectedStatType {
                AttemptEditSheet(skill: skill, outcomeFilter: statType)
            }
        }
        .onAppear {
            startShimmerAnimation()
        }
    }

    // MARK: - Card Header

    private var cardHeader: some View {
        HStack {
            // Skill Name
            Text(skill.name ?? "Unknown")
                .font(.system(size: 16, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
                .lineLimit(1)

            Spacer()

            // Level Badge
            Text("Lv.\(skill.level)")
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .foregroundColor(.yellow)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    Capsule()
                        .fill(Color.black.opacity(0.5))
                )
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.15, green: 0.15, blue: 0.2),
                    Color(red: 0.1, green: 0.1, blue: 0.12),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }

    // MARK: - Creature Display

    private var creatureDisplay: some View {
        ZStack {
            // Dark arena background
            RoundedRectangle(cornerRadius: 8)
                .fill(
                    RadialGradient(
                        colors: [
                            Color(red: 0.15, green: 0.15, blue: 0.18),
                            Color(red: 0.08, green: 0.08, blue: 0.1),
                        ],
                        center: .center,
                        startRadius: 20,
                        endRadius: 100
                    )
                )
                .padding(8)

            // Grid pattern
            CardGridPattern()
                .stroke(Color.white.opacity(0.05), lineWidth: 0.5)
                .padding(8)

            // Creature Sprite
            Image("creature_stage\(state.evolutionStage)")
                .resizable()
                .interpolation(.none)
                .aspectRatio(contentMode: .fit)
                .frame(width: 80, height: 80)
                .colorMultiply(creatureColor)
                .shadow(color: creatureColor.opacity(0.6), radius: 12)
                .shadow(color: creatureColor.opacity(0.3), radius: 24)
        }
    }

    private var creatureColor: Color {
        switch state.mood {
        case .happy:
            return Color(hue: 0.5, saturation: state.health, brightness: 0.9)
        case .neutral:
            return Color(hue: 0.6, saturation: state.health * 0.7, brightness: 0.8)
        case .angry:
            return Color(hue: 0.05, saturation: state.health, brightness: 0.9)
        case .starving:
            return Color.gray.opacity(0.5)
        }
    }

    // MARK: - Stats Grid

    private var statsGrid: some View {
        VStack(spacing: 6) {
            // Row 1: Hits, Bobbles, No-Throws
            HStack(spacing: 8) {
                ForEach(stats.prefix(3), id: \.label) { stat in
                    statButton(stat: stat)
                }
            }

            // Row 2: Athlete Falls, Building Falls
            HStack(spacing: 8) {
                ForEach(stats.suffix(2), id: \.label) { stat in
                    statButton(stat: stat)
                }
            }
        }
    }

    private func statButton(stat: (label: String, icon: String, count: Int, color: Color))
        -> some View
    {
        Button {
            selectedStatType = stat.label.replacingOccurrences(of: "s", with: "")
                .replacingOccurrences(of: " Fall", with: " Fall")  // Keep "Fall" as is
            // Map plural to outcome names
            switch stat.label {
            case "Hits": selectedStatType = "Hit"
            case "Bobbles": selectedStatType = "Bobble"
            case "No-Throws": selectedStatType = "No-Throw"
            case "Athlete Falls": selectedStatType = "Athlete Fall"
            case "Building Falls": selectedStatType = "Building Fall"
            default: break
            }
            showingStatsEditor = true
        } label: {
            HStack(spacing: 4) {
                Image(systemName: stat.icon)
                    .font(.system(size: 10))
                Text("\(stat.count)")
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
            }
            .foregroundColor(stat.color)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .background(stat.color.opacity(0.15))
            .cornerRadius(6)
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(stat.color.opacity(0.3), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Card Footer

    private var cardFooter: some View {
        HStack {
            // Streak
            HStack(spacing: 4) {
                Image(systemName: "flame.fill")
                    .foregroundColor(.orange)
                Text("\(skill.currentStreak)")
                    .font(.system(size: 14, weight: .bold, design: .monospaced))
                    .foregroundColor(.orange)
            }

            Spacer()

            // Evolution Stage
            HStack(spacing: 4) {
                Image(systemName: "star.fill")
                    .foregroundColor(.yellow)
                Text("Stage \(state.evolutionStage)")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.yellow.opacity(0.8))
            }

            Spacer()

            // Health
            HStack(spacing: 4) {
                Image(systemName: "heart.fill")
                    .foregroundColor(.red)
                Text("\(Int(state.health * 100))%")
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundColor(.red.opacity(0.9))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color.black.opacity(0.4))
    }

    // MARK: - Card Background

    private var cardBackground: some View {
        LinearGradient(
            colors: [
                Color(red: 0.12, green: 0.12, blue: 0.16),
                Color(red: 0.08, green: 0.08, blue: 0.1),
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    // MARK: - Holographic Shimmer

    private var shimmerOverlay: some View {
        GeometryReader { geometry in
            LinearGradient(
                colors: [
                    .clear,
                    .white.opacity(0.1),
                    .white.opacity(0.2),
                    .white.opacity(0.1),
                    .clear,
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(width: 100)
            .offset(x: shimmerOffset)
            .mask(
                RoundedRectangle(cornerRadius: 16)
            )
        }
        .allowsHitTesting(false)
    }

    private func startShimmerAnimation() {
        withAnimation(
            .linear(duration: 3.0)
                .repeatForever(autoreverses: false)
        ) {
            shimmerOffset = 400
        }
    }
}

// MARK: - Grid Pattern (Local copy for Dashboard)

private struct CardGridPattern: Shape {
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

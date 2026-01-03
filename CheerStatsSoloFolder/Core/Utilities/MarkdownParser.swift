import Foundation

struct OfficialSkillParsed {
    let name: String
    let category: String
    let difficulty: String
    let level: Int
}

struct MarkdownParser {
    static func mapCategory(section: String?, subcategory: String?) -> String? {
        guard let section = section?.uppercased() else { return nil }
        switch section {
        case "STUNTS":
            return "Stunts" // Simplified categories for personal tracking
        case "TOSSES":
            return "Tosses"
        case "STANDING TUMBLING":
            return "Standing Tumbling"
        case "RUNNING TUMBLING":
            return "Running Tumbling"
        case "PYRAMID":
            return "Pyramid"
        default:
            return "Other"
        }
    }

    static func mapDifficulty(_ header: String?) -> String? {
        guard let header = header?.uppercased() else { return nil }
        if header.contains("LEVEL SKILLS") { return "Level Appropriate" }
        if header.contains("ADVANCED") { return "Advanced" }
        if header.contains("ELITE") { return "Elite" }
        return nil
    }

    static func parseSkills(from contents: String, level: Int) -> [OfficialSkillParsed] {
        var skills: [OfficialSkillParsed] = []
        var currentSection: String?
        var currentSubcategory: String?
        var currentDifficulty: String?

        contents.enumerateLines { raw, _ in
            let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { return }

            if line.hasPrefix("## ") {
                currentSection = String(line.dropFirst(3))
                currentSubcategory = nil
                currentDifficulty = nil
                return
            }

            if line.hasPrefix("### ") {
                let text = String(line.dropFirst(4))
                if let diff = mapDifficulty(text) {
                    currentDifficulty = diff
                } else {
                    currentSubcategory = text
                    currentDifficulty = nil
                }
                return
            }

            if line.hasPrefix("#### ") {
                currentDifficulty = mapDifficulty(String(line.dropFirst(5)))
                return
            }

            if line.hasPrefix("- ") {
                let skillName = String(line.dropFirst(2)).trimmingCharacters(in: .whitespacesAndNewlines)
                guard !skillName.isEmpty else { return }
                
                let category = mapCategory(section: currentSection, subcategory: currentSubcategory) ?? "Other"
                let difficulty = currentDifficulty ?? "Level Appropriate"

                skills.append(OfficialSkillParsed(
                    name: skillName,
                    category: category,
                    difficulty: difficulty,
                    level: level
                ))
            }
        }
        return skills
    }
}

# CheerStats Solo

## Project Overview
CheerStats Solo is a personal tracking application designed for individual cheerleading athletes. It allows users to log their skills, track performance outcomes (Hits, Bobbles, Falls), and monitor their progress through streaks and historical data. The app comes preloaded with official cheerleading skills (Levels 1-6) derived from industry standards.

## Key Features
-   **Smart Skill Entry:** An intuitive "Log" interface that invites users to type what they are working on. It instantly suggests official skills or allows creating custom skills on the fly.
-   **Skill Library:** Comprehensive database of official skills (Stunts, Tumbling, Jumps, Tosses) for Levels 1-6.
-   **Quick Logging:** Streamlined interface for logging attempts with outcomes:
    *   **HIT:** Increments current streak and best streak.
    *   **Bobble:** Resets current streak.
    *   **Athlete Fall / Building Fall:** Resets current streak.
    *   **No-Throw:** Does not affect streak.
-   **Dashboard:**
    *   **Empty State Guidance:** Guides new users to the Log tab to start tracking.
    *   **Top Streaks:** Horizontally scrolling view of current best active streaks.
    *   **Recent Activity:** Feed of the latest logged attempts.
-   **Analytics:** Basic tracking of current and all-time best streaks per skill.
-   **Search & Filter:** Find skills by name or category (e.g., "Standing Tumbling", "Stunts").

## Architecture
The application is built using **SwiftUI** and follows a lightweight **MVVM** pattern, leveraging **Core Data** for persistence.

### Core Data Model
*   **Skill:** Represents a distinct cheerleading skill.
    *   `name`: String
    *   `category`: String (e.g., "Stunts")
    *   `difficulty`: String
    *   `level`: Int16
    *   `currentStreak`: Int16
    *   `bestStreak`: Int16
*   **Attempt:** Represents a single log entry for a skill.
    *   `date`: Date
    *   `outcome`: String (Hit, Bobble, etc.)
    *   `notes`: String
    *   `skill`: Relationship to `Skill`

### Folder Structure
```
CheerStatsSolo/
├── App/                  # App entry point and Main Content View
├── Core/
│   ├── Data/             # Core Data Persistence and Models
│   └── Utilities/        # Helpers (MarkdownParser)
├── Features/
│   ├── Dashboard/        # Home screen with stats
│   ├── Skills/           # Skill list and details
│   └── Logging/          # Interaction flow for logging attempts
└── Resources/
    └── OfficialScoring/  # Markdown files for seeding data
```

## Setup Instructions

### Prerequisites
*   Xcode 15.0+
*   iOS 16.0+ Target

### Installation
1.  **Clone the repository.**
2.  **Open in Xcode:** Open `CheerStatsSoloFolder.xcodeproj`.
3.  **Build Phase Check:** Ensure `SwiftLint` is installed if you wish to enforce style guidelines (optional).
4.  **Run:** Select your target simulator or device and press `Cmd + R`.

### Data Seeding
On the first launch, the app checks if the database is empty. If so, it parses the markdown files located in `Resources/OfficialScoring` and populates the Core Data store with official skills.

*Note: If skills do not appear, ensure the `.md` files are included in the "Copy Bundle Resources" build phase.*

## Contribution Guidelines
1.  **Architecture:** Stick to SwiftUI views binding directly to Core Data via `@FetchRequest` where possible for live updates.
2.  **Formatting:** Keep code clean and concise.
3.  **Core Data:** Changes to the data model must include a mapping model or lightweight migration if the app is already in production.
4.  **Logging:** Use standard print statements for debugging non-critical issues.

---
*Last Updated: January 2, 2026*
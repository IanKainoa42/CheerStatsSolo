# CheerStats Solo

## Project Overview
CheerStats Solo is a personal tracking application designed for individual cheerleading athletes. It allows users to log their skills, track performance outcomes (Hits, Bobbles, Falls), and monitor their progress through streaks and historical data. The app comes preloaded with official cheerleading skills (Levels 1-6) derived from industry standards.

## Key Features
-   **Tamagotchi-Style Creature Tracker:** Visual representation of skill progress through an animated pixel art creature that:
    *   **Evolves** through 6 stages based on practice volume (every 20 attempts)
    *   **Changes mood/color** based on performance (happy=cyan, angry=red, starving=gray)
    *   **Grows and shrinks** dynamically based on success rate
    *   **Decays over time** with hourly HP loss (1 HP/hour, gentle decline over 2-3 days)
    *   **Animates continuously** with idle floating and feed reactions
-   **Smart Skill Entry:** An intuitive "Log" interface that invites users to type what they are working on. It instantly suggests official skills or allows creating custom skills on the fly.
-   **Skill Library:** Comprehensive database of official skills (Stunts, Tumbling, Jumps, Tosses) for Levels 1-6.
-   **Quick Logging:** Streamlined interface for logging attempts with outcomes:
    *   **HIT:** Increments current streak and best streak, feeds the creature.
    *   **Bobble:** Resets current streak.
    *   **Athlete Fall / Building Fall:** Resets current streak.
    *   **No-Throw:** Does not affect streak.
-   **Dashboard:**
    *   **Empty State Guidance:** Guides new users to the Log tab to start tracking.
    *   **Top Streaks:** Horizontally scrolling view of current best active streaks.
    *   **Recent Activity:** Feed of the latest logged attempts.
-   **Analytics:** Basic tracking of current and all-time best streaks per skill.
-   **Search & Filter:** Find skills by name or category (e.g., "Standing Tumbling", "Stunts").

---

## User Onboarding Guide

### 🥚 The Core Concept: Pick a Skill, Hatch a Creature

**Each skill you practice becomes a creature that you must FEED with your practice attempts!**

When you first open the app, you'll be on the **"My Creatures"** screen:
1. Type a skill name in the search bar (e.g., "Lib", "Full-Up", "Basket Toss")
2. Tap **"Hatch [skill name]"** to create your new creature
3. Your creature starts at **Level 0** with **0 streak**

### 🍖 Feeding Your Creature (Logging Outcomes)

Once you select a creature, you enter **Care Mode** with these arcade-style action buttons:

| Button | Outcome | Effect on Creature |
|--------|---------|-------------------|
| ✅ Green | **HIT** | 🎉 Streak +1, level up every 10 hits! |
| 🔘 Gray | **No-Throw** | 😔 Streak resets to 0 |
| ⚠️ Yellow | **Bobble** | 😬 Neutral - no streak change |
| 🧡 Orange | **Athlete Fall** | 💢 Streak resets to 0 |
| ❤️ Red | **Building Fall** | 💔 **SEVERE** - Streak = 0 AND Level -1! |

### 📊 Creature Stats (LCD HUD)

- **STK** = Current Streak (consecutive hits)
- **HP** = Health (depletes 1 per hour without practice!)
- **LVL** = Evolution Stage (0-5)
- **HITS** / **ATT** = Total hits and attempts
- **BEST** = Best streak ever

### 🦎 Evolution Stages

| Stage | Requirement |
|-------|-------------|
| 0 | 0-19 attempts |
| 1 | 20-39 attempts |
| 2 | 40-59 attempts |
| 3 | 60-79 attempts |
| 4 | 80-99 attempts |
| 5 | 100+ attempts |

### 😊 Creature Moods

- 🌟 **Happy** (Cyan) - Streak ≥ 5
- 😐 **Neutral** (Blue) - Normal performance
- 😠 **Angry** (Red) - Streak = 0 and < 50% success
- 💀 **Starving** (Gray) - No practice in 72+ hours

### ⏰ HP Decay System

Your creature loses **1 HP per hour** without practice! After 70+ hours → minimum 30% HP.

### 💡 Quick Start Tips

1. **Start with ONE skill** - Pick your most important stunt
2. **Be honest!** - Log outcomes accurately
3. **Practice daily** - HP decays hourly
4. **Chase streaks** - Every 10 hits = level up!
5. **Avoid building falls** - They cost you a level!

---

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

#### Skill Extensions (for Creature State)
*   `lastPracticeDate`: Computed property for most recent attempt
*   `successRate`: Computed property (hits / total attempts)
*   `totalAttempts`: Count of all attempts
*   `hoursSinceLastPractice`: Time decay calculation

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
│   └── Logging/          # Creature visualization and attempt logging
│       ├── CreatureView.swift  # Animated Tamagotchi-style creature
│       ├── LogAttemptView.swift
│       ├── TactileButton.swift
│       └── NeonTallyView.swift (legacy)
└── Resources/
    ├── OfficialScoring/  # Markdown files for seeding data
    └── Assets.xcassets/
        └── creature_stage0-5.imageset  # 64x64 pixel art sprites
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
*Last Updated: January 3, 2026 - Added in-app onboarding flow and user documentation*
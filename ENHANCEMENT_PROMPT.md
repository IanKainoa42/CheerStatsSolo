# CheerStatsSolo Enhancement: Fast Daily Logging with Accurate Streak Tracking

You are a senior iOS engineer + product-minded UX designer. Enhance the existing **CheerStatsSolo** SwiftUI iOS app to support fast daily logging of cheerleading skills with accurate streak tracking.

## Current State Analysis

**Existing Architecture:**
- Core Data (not SwiftData) with `Skill` and `Attempt` models
- SwiftUI views organized by feature (Dashboard, Logging, Onboarding, Skills)
- Simple streak calculation (increments on "Hit", resets on failures)
- Tab-based navigation: Log, Dashboard, Skills
- **Note**: Currently has seed data loading official skills from markdown files - this should be removed. All skills should be user-created.

**Existing Models:**
- `Skill`: id, name, difficulty, category, level, currentStreak, bestStreak, attempts (relationship)
- `Attempt`: id, date, outcome, notes, skill (relationship)

**Existing Outcomes:**
- Hit, Bobble, No-Throw, Athlete Fall, Building Fall

**Important Change Required:**
- Remove seed data functionality from `Persistence.swift`
- Skills should only be created by users (via LogAttemptView or new skill creation flow)
- Simplify Skill model: difficulty, category, level may be optional or removed if not needed for user-created skills

## Core Problem

Users need the lowest-friction way to log "I practiced X today" (or multiple times today) and the app must store logs in strict chronological order so streaks are computed correctly (including time zones, late-night edge cases, and backfilled entries).

## Tech Constraints

- **Keep Core Data** (existing architecture)
- SwiftUI + Core Data
- iOS 17+ target
- Clean architecture: Models + data layer + streak engine + UI
- Write code that compiles. Add comments where logic is subtle.
- Include lightweight unit tests for the streak engine.

## MVP Enhancements

### 1) Enhanced Skills List
- **Current**: Shows user-created skills with current streak, navigation to detail
- **Enhance**: 
  - Show today's attempt count per skill
  - Show last logged time (relative: "2h ago", "yesterday")
  - Add quick logging gesture directly from list (see #2)
  - Add "+" button or empty state to create first skill if list is empty
  - Allow editing/deleting skills (swipe to delete, edit name/emoji/color)
  - **Empty State**: When no skills exist, show friendly message with "Create Your First Skill" button

### 1a) Skill Creation UX
- **User-created only**: All skills must be created by the user (no pre-seeded data)
- **Simple creation flow**:
  - Name (required) - text field
  - Emoji/icon (optional) - emoji picker or icon selector
  - Color (optional) - color picker for visual distinction
  - Create button → skill appears in list immediately
- **Quick creation**: From LogAttemptView, typing a new skill name and selecting "Create" should be seamless
- **No complexity**: Remove difficulty, category, level fields from creation (or make them optional/hidden)

### 2) Fast Logging UX (must be gesture-first)
- **Current**: Full-screen LogAttemptView with skill selection → outcome buttons
- **Enhance**:
  - On the main skills list, allow quick "+1 Hit" via swipe/drag/tap gesture (choose the fastest, most reliable pattern)
  - Provide an "undo" affordance after a log action (toast or banner)
  - Allow long-press to open quick actions: +1 Hit, +1 Bobble, Remove Last, Add Note, View History
  - Keep existing full LogAttemptView for detailed logging
  - **Skill Creation**: Simplify skill creation - allow quick creation from empty state or "+" button with just name (emoji/color optional)

### 3) Logging Model + Chronological Integrity
- **Current**: Attempt stores date, outcome, notes, skill
- **Enhance**:
  - Add `source` field to Attempt (manual/voice/widget) - use String attribute
  - Add `countDelta` field (default +1, for future multi-count support) - use Int16
  - Enforce chronological order in storage and when computing streaks
  - Provide a "History" screen per skill that is grouped by day and sorted correctly
  - Ensure all date operations use user's current calendar + time zone

### 4) Streak Tracking Rules (be explicit and correct)
- **Current**: Simple increment/reset logic in LogAttemptView
- **Replace with proper StreakEngine**:
  - Streaks are based on "days with at least one positive log" (Hit) for that skill
  - Use user's current calendar + time zone
  - Handle:
    - Multiple logs per day (still counts as one day for streak)
    - Backfilled logs (logging yesterday should update streak correctly)
    - Deletion of a log entry (streak recalculates)
    - Daylight savings transitions
    - Edge cases around midnight (11:59 PM vs 12:01 AM)
  - Output:
    - `currentStreak` length (Int16)
    - `bestStreak` length (Int16)
    - `lastActiveDay` (DateComponents or startOfDay Date) - store as Date attribute

### 5) Voice Integration (minimal but real)
- Add an AppIntent / Siri phrase support:
  - "Log [SkillName] as Hit" increments that skill by 1 for today
  - "Log [SkillName]" (defaults to Hit)
- Include fallback if skill name not found (open app to choose)

### 6) Widgets (simple but functional)
- Add a small widget showing:
  - Top 3 skills (most recently logged or user-pinned - add `isPinned` Bool to Skill)
  - Each has a "+" button to log quickly (opens app or uses AppIntent)
- Use AppIntents for widget actions

## Deliverables

### Architecture Changes

1. **New Core Module: `Core/StreakEngine/`**
   - `StreakEngine.swift` - Pure functions for streak calculation
   - `StreakEngineTests.swift` - Unit tests

2. **Enhanced Data Models**
   - Update `Attempt` model (add source, countDelta)
   - Update `Skill` model (add isPinned, lastActiveDay, emoji, color - for user customization)
   - Simplify `Skill` model: make difficulty, category, level optional (or remove if not needed for user-created skills)
   - Update Core Data schema
   - **Remove seed data** from Persistence.swift

3. **Enhanced Views**
   - `SkillListView.swift` - Add gesture-based quick logging, empty state, create skill button
   - `SkillDetailView.swift` - Enhanced history with day grouping, edit/delete skill
   - New: `QuickLogUndoView.swift` - Toast/banner for undo
   - New: `CreateSkillView.swift` - Simple skill creation (name, optional emoji/color)
   - Update: `LogAttemptView.swift` - Remove official skills filtering, focus on user-created skills

4. **New Features**
   - `Features/Logging/QuickLogGesture.swift` - Gesture recognizer
   - `Features/Voice/LogSkillIntent.swift` - AppIntent for Siri
   - `Features/Widgets/CheerStatsWidget.swift` - Widget extension

5. **Repository Pattern**
   - `Core/Data/AttemptRepository.swift` - Centralized attempt logging
   - `Core/Data/StreakRepository.swift` - Streak calculation coordination

### Implementation Details

#### StreakEngine Requirements
- Pure functions where possible (testable)
- Input: Array of Attempts (sorted by date)
- Output: StreakResult struct with currentStreak, bestStreak, lastActiveDay
- Handle timezone-aware day calculations
- Handle DST transitions correctly

#### Gesture Pattern Proposal
- **Primary**: Tap skill row → quick "+1 Hit" (with haptic feedback)
- **Secondary**: Long-press → context menu with options
- **Alternative**: Swipe right → +1 Hit, Swipe left → undo last
- **Recommendation**: Start with tap + undo banner (simplest, most reliable)

#### Unit Tests Required
- Same-day multiple logs (should count as 1 day for streak)
- 3-day streak, miss a day (streak breaks)
- Backfill yesterday repairs streak
- Logs around midnight (11:59 PM and 12:01 AM same day)
- DST boundary example (spring forward, fall back)
- Delete middle log entry (recalculates correctly)

## UX Guidance

- Optimize for one-handed, <2 seconds to log
- Avoid modal overload; prioritize inline gestures + subtle confirmations
- Make it feel "buttery": minimal taps, instant feedback, haptics (where appropriate)
- Keep existing neon/tactile aesthetic
- Undo should be prominent but not intrusive (banner with 3-5 second timeout)

## Migration Strategy

1. **Phase 0**: Remove seed data functionality, ensure all skills are user-created
2. **Phase 1**: Add new fields to Core Data models (with default values), simplify Skill model
3. **Phase 2**: Implement StreakEngine and replace simple streak logic
4. **Phase 3**: Add gesture-based quick logging
5. **Phase 4**: Add voice + widget support

## Code Structure

```
CheerStatsSoloFolder/
├── Core/
│   ├── Data/
│   │   ├── Models/
│   │   │   ├── Skill.swift (enhanced)
│   │   │   ├── Attempt.swift (enhanced)
│   │   ├── AttemptRepository.swift (new)
│   │   ├── StreakRepository.swift (new)
│   │   └── Persistence.swift (existing)
│   ├── StreakEngine/ (new)
│   │   ├── StreakEngine.swift
│   │   └── StreakResult.swift
│   └── Utilities/ (existing)
├── Features/
│   ├── Logging/
│   │   ├── LogAttemptView.swift (existing, keep)
│   │   ├── QuickLogGesture.swift (new)
│   │   └── QuickLogUndoView.swift (new)
│   ├── Skills/
│   │   ├── SkillListView.swift (enhanced)
│   │   └── CreateSkillView.swift (new)
│   ├── Voice/ (new)
│   │   └── LogSkillIntent.swift
│   └── Widgets/ (new)
│       └── CheerStatsWidget.swift
└── Tests/
    └── StreakEngineTests.swift (new)
```

## Testing Checklist

- [ ] Seed data removed, app starts with empty skill list
- [ ] Users can create skills easily
- [ ] Users can edit/delete skills
- [ ] StreakEngine unit tests pass
- [ ] Quick logging from list works
- [ ] Undo works correctly
- [ ] Backfill updates streak
- [ ] Delete recalculates streak
- [ ] Voice intent works
- [ ] Widget displays and actions work
- [ ] Timezone edge cases handled
- [ ] DST transitions handled
- [ ] Midnight edge cases handled

## Next Steps

1. Propose the UX interaction pattern for logging (gesture details)
2. Outline the architecture & data model changes
3. Generate the code file-by-file
4. Add tests
5. Explain briefly how to run and where to customize


## 2024-05-23 - [Grouping Semantic Elements]
**Learning:** In dashboard-style views with "Label + Value" pairs (like scoreboards), VoiceOver users have to swipe twice for every single metric.
**Action:** Use `.accessibilityElement(children: .combine)` on the container and provide a custom `.accessibilityLabel` (e.g., "Streak: 12") to reduce swipe fatigue.

## 2024-05-24 - [Game Character Accessibility]
**Learning:** Dynamic characters (like game sprites) are often ignored by screen readers, leaving blind users unaware of the character's state or position.
**Action:** Use `.accessibilityLabel` to name the character and `.accessibilityValue` to describe its dynamic state (e.g., "Happy mood, Level 2"). Add `.accessibilityHint` to explain controls.

## 2024-05-25 - [Context-Aware Game Controls]
**Learning:** Reusable game control components (like a D-Pad or A/B buttons) often have generic labels ("A", "B") which are meaningless to blind users when mapped to specific app functions (e.g., "Log Attempt").
**Action:** Update reusable control components to accept optional `accessibilityLabel` parameters, allowing parent views to inject context-specific descriptions (e.g., "A, Log Attempt") while keeping the visual UI generic.

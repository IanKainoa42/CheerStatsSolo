## 2024-05-23 - [Grouping Semantic Elements]
**Learning:** In dashboard-style views with "Label + Value" pairs (like scoreboards), VoiceOver users have to swipe twice for every single metric.
**Action:** Use `.accessibilityElement(children: .combine)` on the container and provide a custom `.accessibilityLabel` (e.g., "Streak: 12") to reduce swipe fatigue.

## 2024-05-24 - [Game Character Accessibility]
**Learning:** Dynamic characters (like game sprites) are often ignored by screen readers, leaving blind users unaware of the character's state or position.
**Action:** Use `.accessibilityLabel` to name the character and `.accessibilityValue` to describe its dynamic state (e.g., "Happy mood, Level 2"). Add `.accessibilityHint` to explain controls.

## 2024-05-25 - [Context-Aware Game Controls]
**Learning:** Reusable game control components (like a D-Pad or A/B buttons) often have generic labels ("A", "B") which are meaningless to blind users when mapped to specific app functions (e.g., "Log Attempt").
**Action:** Update reusable control components to accept optional `accessibilityLabel` parameters, allowing parent views to inject context-specific descriptions (e.g., "A, Log Attempt") while keeping the visual UI generic.

## 2024-05-26 - [Streamlined Onboarding Navigation]
**Learning:** Decorative images in onboarding flows create noise for screen reader users, delaying access to critical value proposition text.
**Action:** Apply `.accessibilityHidden(true)` to decorative illustrations and use `.accessibilityAddTraits(.isHeader)` on page titles to allow rapid navigation via headings.

## 2024-05-27 - [Input Limit Feedback]
**Learning:** Text fields with silent character truncation cause user frustration and confusion when the limit is reached without warning.
**Action:** Always pair hard character limits with a visible "X/Y" counter and triggered haptic feedback (e.g., `UINotificationFeedbackGenerator(.warning)`) when the limit is hit.

## 2026-01-02 - [Empty Search as Action]
**Learning:** When a search yields no results, users often want to create the item they were looking for. A static "No results" message is a dead end.
**Action:** Transform empty search states into actionable "Create [Search Term]" buttons to reduce friction and save user input.

## 2024-05-28 - [Keyboard Mapping for Custom Hardware UI]
**Learning:** Custom UI components that mimic hardware (e.g., Game Boy controls) are highly intuitive for touch but inaccessible to keyboard users (iPad/Mac).
**Action:** Map physical hardware metaphors directly to keyboard keys (e.g., A button -> 'a' key, D-Pad -> Arrow keys) using `.keyboardShortcut` to support power users and accessibility without UI clutter.

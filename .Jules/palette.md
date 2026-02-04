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

## 2026-01-02 - [Haptic Latency & Feel]
**Learning:** Initializing haptic generators on every tap causes perceptible lag and missed beats, especially in rapid sequences.
**Action:** Always store `UIImpactFeedbackGenerator` in `@State` and call `.prepare()` on view appearance to ensure instant, crisp feedback.

## 2026-01-03 - [Consequence Clarity]
**Learning:** Buttons like "Partial" or "Missed" are ambiguous to screen reader users regarding their effect on critical stats like streaks.
**Action:** Use `.accessibilityHint` to explicitly state the consequence of the action (e.g., "Resets your current streak to zero") when the label alone implies a neutral outcome.

## 2026-05-21 - [Affordance in Navigation]
**Learning:** Text-only buttons like "NEXT" can feel flat and disconnected from the forward motion of onboarding flows.
**Action:** Pair action verbs with directional icons (e.g., `arrow.right`) to create a stronger sense of progression and visual affordance, matching the button style to other primary actions in the app.

## 2026-05-24 - [Semantic Transition in Onboarding]
**Learning:** Using a generic "Finish" or "Done" button at the end of onboarding misses an opportunity to prime the user for the next specific action.
**Action:** Change the final button's label and icon (e.g., "BEGIN MISSION" with a `target` icon) to explicitly signal the transition from passive learning to active engagement.

## 2026-05-25 - [Keyboard Shortcuts for Custom Controls]
**Learning:** Custom UI controls (like game buttons) often lack keyboard support, alienating users with external keyboards (iPad/Mac Catalyst).
**Action:** Implement `.keyboardShortcut` support in custom button components, ensuring they map to logical keys (e.g., 'A' -> 'A', 'B' -> 'B') to mirror the physical or visual label.

## 2026-05-28 - [Actionable Empty States]
**Learning:** Static instructions in empty states (e.g., "Close this to do X") are dead ends that frustrate users.
**Action:** Replace instruction text with direct action buttons (e.g., "Log First Attempt") that automatically navigate the user to the intended task.

## 2026-05-28 - [Header Trait Navigation]
**Learning:** Visual headers (bold text) are often missed by VoiceOver rotor navigation, forcing users to swipe through every element.
**Action:** Apply `.accessibilityAddTraits(.isHeader)` to all section titles to allow rapid navigation by headings.

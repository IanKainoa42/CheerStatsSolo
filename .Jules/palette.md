## 2024-05-23 - [Grouping Semantic Elements]
**Learning:** In dashboard-style views with "Label + Value" pairs (like scoreboards), VoiceOver users have to swipe twice for every single metric.
**Action:** Use `.accessibilityElement(children: .combine)` on the container and provide a custom `.accessibilityLabel` (e.g., "Streak: 12") to reduce swipe fatigue.

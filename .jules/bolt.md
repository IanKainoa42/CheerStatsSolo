# Bolt's Journal

## 2024-05-22 - Initial Entry
**Learning:** This journal tracks critical performance learnings.
**Action:** Consult before starting optimizations.

## 2024-05-23 - Shared Formatter Pattern
**Learning:** `RelativeDateTimeFormatter` instantiation is expensive. `SkillRowView` was instantiating it per row. The memory suggested `Formatters.relativeDateTimeFormatter` existed, but it didn't. This indicates a gap between "expected" architecture and actual code.
**Action:** When `RelativeDateTimeFormatter` is needed in a loop/list (and `Text(style: .relative)` isn't suitable), always check for or create a static shared instance in `Core/Utilities/Formatters.swift`.

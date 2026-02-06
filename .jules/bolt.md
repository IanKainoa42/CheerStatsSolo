# Bolt's Journal

## 2024-05-22 - Initial Entry
**Learning:** This journal tracks critical performance learnings.
**Action:** Consult before starting optimizations.

## 2024-05-23 - Shared Formatter Pattern
**Learning:** `RelativeDateTimeFormatter` instantiation is expensive. `SkillRowView` was instantiating it per row. The memory suggested `Formatters.relativeDateTimeFormatter` existed, but it didn't. This indicates a gap between "expected" architecture and actual code.
**Action:** When `RelativeDateTimeFormatter` is needed in a loop/list (and `Text(style: .relative)` isn't suitable), always check for or create a static shared instance in `Core/Utilities/Formatters.swift`.

## 2024-05-24 - Calendar Instance Caching
**Learning:** `Calendar.current` returns a copy of the calendar, making it expensive to access in tight loops (like `List` rows). `SkillRowView` was accessing it in a computed property.
**Action:** Use a shared static instance (e.g., `Formatters.calendar`) for read-only calendar operations in lists, accepting that it captures the locale at launch time (or use `autoupdatingCurrent` if dynamic updates are strictly required, but be recursive of its own overhead).

## 2024-05-25 - Redundant ButtonStyle Application
**Learning:** `GameBoyControlsView` applied `.buttonStyle` both in the `buttonContent` builder and in the `body`. Since the style binds to `@State`, this caused double state updates and likely double animations for every press. Also, `let btn =` assignment in a `@ViewBuilder` resulted in invisible buttons (or at least confusing code).
**Action:** When extracting subviews or using builders, ensure modifiers (especially those with state bindings) are applied only once. Check that builders actually return their content (avoid `let` without usage).

## 2024-05-26 - Double Haptics & Loop Haptics
**Learning:** `CreatureHabitatView` was triggering haptics in an auto-walk timer (battery drain) and also in response to `GameBoyControlsView` callbacks. Since `GameBoyControlsView` already handled haptics, the manual press resulted in a double-vibration.
**Action:** Always check if a reusable control component handles its own haptics before adding them to the parent's callback handler. Avoid haptics in automated loops (timers) unless explicitly intended as an alarm/notification.

## 2026-02-02 - Vectorized Validation vs Iteration
**Learning:** Iterating over a Pandas DataFrame with `iterrows` to validate fields is extremely slow (O(N)). Even when detailed error reporting is required per-row, it is vastly faster (~30x) to use vectorized boolean masks to identify the small subset of invalid rows first, and then only iterate over that subset to construct the complex error messages.
**Action:** Always prefer vectorized boolean logic for validation. Only drop to `iterrows` or loops for the "unhappy path" (invalid rows) when complex, row-specific feedback is strictly required.

## 2026-02-03 - Vectorized Binning with pd.cut
**Learning:** Using `df.apply(lambda x: ...)` for numerical binning is slow (O(N)). `pd.cut` provides a vectorized O(1) (conceptually, optimized C) alternative that is significantly faster (~12x). However, `pd.cut` preserves `NaN` (returns `NaN`), whereas a simple lambda like `x >= 5` returns `False` for `NaN`, which might default to an "else" category (e.g., "Intermediate").
**Action:** Replace numerical conditional binning with `pd.cut`. Be mindful of `NaN` handling behavior differences: `pd.cut` is often more correct (propagating missing data) but verify that downstream consumers don't rely on implicit "else" fallback for `NaN`.

## 2026-02-27 - Vectorized String Ops vs Apply
**Learning:** For simple Python string functions (e.g., `strip().startswith()`) on Object/String columns in Pandas, `df.apply()` is often faster than vectorized `.str` accessors because `.str` methods create intermediate Series objects for each step (allocating memory), whereas `apply` iterates efficiently in Python without intermediate allocations.
**Action:** Benchmark simple string operations. If chaining multiple `.str` methods, consider `apply` or list comprehension if memory allocation overhead outweighs iteration cost.

## 2026-02-27 - Bulk Insert vs Iterrows
**Learning:** `Loader.load_data` was using `iterrows` to resolve Foreign Keys and check for existing records one-by-one, which is O(N) DB queries. Refactoring to fetch existing records in bulk, map IDs in memory using Pandas `merge`, and perform `bulk_insert_mappings` resulted in massive performance gains (O(1) DB roundtrips).
**Action:** Avoid `iterrows` for DB loading. Use "Fetch All -> Map in Memory -> Bulk Insert" pattern. When using `bulk_insert_mappings`, remember to manually generate UUIDs if relying on Python-side defaults, as ORM defaults are bypassed.

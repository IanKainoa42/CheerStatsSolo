# Bolt's Journal

## 2024-05-22 - Initial Entry
**Learning:** This journal tracks critical performance learnings.
**Action:** Consult before starting optimizations.

## 2024-05-24 - Main Thread Sorting
**Learning:** Found data sorting operations happening inside `DispatchQueue.main.async` blocks. This blocks the main thread unnecessarily when the data is already available in a background thread.
**Action:** Always perform sorting and data processing in the background context before dispatching to the main thread for UI updates.

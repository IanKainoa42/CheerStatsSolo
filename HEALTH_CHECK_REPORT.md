# CheerStats Solo - App-Wide Health Check Report

**Generated:** 2024  
**Language/Stack:** Swift 5.9+, SwiftUI, Core Data, iOS 16+/macOS 13+  
**Project Type:** iOS/macOS Application

---

## A) Executive Summary

- **Overall Health:** 🟡 **Moderate Risk** - Functional but has production-critical issues that could cause crashes and poor user experience
- **Biggest Risks:**
  1. **fatalError in production code** (Persistence.swift:16) - App will crash on Core Data initialization failure
  2. **Invalid deployment target** (iOS 26.2) - Build configuration error that will prevent successful builds
  3. **Zero test coverage** - No unit tests, UI tests, or integration tests exist
- **Fastest Wins:**
  1. Replace `fatalError` with proper error handling (15 min)
  2. Fix deployment target to valid iOS version (2 min)
  3. Add accessibility labels to all interactive elements (30 min)
  4. Extract duplicate `outcomeColor` logic into shared utility (10 min)
- **Code Quality:** Clean SwiftUI patterns, but missing error handling, accessibility, and testing infrastructure
- **Architecture:** Simple and appropriate for app size, but Core Data operations need thread safety review
- **Performance:** Generally good, but N+1 query pattern in `LogAttemptView` could impact performance with large datasets
- **Security:** Basic input sanitization present, but missing Info.plist usage descriptions if app expands features

---

## B) Top 3 Impact Fixes

| Title | Why It Matters | Impact | Effort | Files | Patch | Risk/Tests |
|-------|----------------|--------|--------|-------|-------|------------|
| **Replace fatalError with Graceful Error Handling** | The app will crash immediately if Core Data fails to initialize (corrupted store, disk full, permissions). Users lose all data access with no recovery path. This is a production crash waiting to happen. | **High** - Crash rate, stability | **S** (15 min) | `CheerStatsSoloFolder/Core/Data/Persistence.swift:16` | ```swift // Replace: fatalError("Unresolved error \(error), \(error.userInfo)") // With: let nsError = error as NSError Logger.coreData.error("Core Data initialization failed: \(nsError), \(nsError.userInfo)") // Show user-friendly error alert or fallback to in-memory store ``` | **Low risk** - Add unit test: `testPersistenceController_HandlesCorruptedStore()` |
| **Fix Invalid iOS Deployment Target** | iOS 26.2 doesn't exist (current max is ~iOS 18). This will cause build failures and prevent app from running on any device. Likely a typo (should be 16.2 or 17.0). | **High** - Build reliability | **S** (2 min) | `CheerStatsSoloFolder.xcodeproj/project.pbxproj:258,316` | ```swift // Change: IPHONEOS_DEPLOYMENT_TARGET = 26.2; // To: IPHONEOS_DEPLOYMENT_TARGET = 16.0; // Or: IPHONEOS_DEPLOYMENT_TARGET = 17.0; ``` | **None** - No code changes, just config |
| **Move Core Data Count Queries Out of View Body** | `calculateAttempts()` and `calculateHits()` in `ActiveLoggingView` perform synchronous Core Data queries every time the view body recomputes. With many attempts, this causes UI jank and blocks the main thread. | **Med** - Performance, jank | **M** (45 min) | `CheerStatsSoloFolder/Features/Logging/LogAttemptView.swift:173-195` | ```swift // Replace synchronous count queries with @State + async fetch: @State private var attemptCount = 0 @State private var hitCount = 0 // In onAppear or after save: Task { await updateCounts() } private func updateCounts() async { let context = viewContext // Use background context for heavy work let bgContext = container.newBackgroundContext() await bgContext.perform { // ... count logic } await MainActor.run { attemptCount = count attemptHitCount = hitCount } } ``` | **Low risk** - Add test: `testActiveLoggingView_UpdatesCountsAfterSave()` |

---

## C) Issue Inventory

### Major Issues [bug] [crash] [perf]

1. **Production fatalError on Core Data init failure**  
   - `CheerStatsSoloFolder/Core/Data/Persistence.swift:16`  
   - **Fix:** Replace with error logging + user alert or in-memory fallback

2. **Invalid iOS deployment target (26.2)**  
   - `CheerStatsSoloFolder.xcodeproj/project.pbxproj:258,316`  
   - **Fix:** Change to valid version (16.0 or 17.0)

3. **Synchronous Core Data count queries in view body**  
   - `CheerStatsSoloFolder/Features/Logging/LogAttemptView.swift:173-195`  
   - **Impact:** UI jank with large datasets  
   - **Fix:** Move to async Task with background context

4. **No error handling UI for Core Data save failures**  
   - `CheerStatsSoloFolder/Features/Logging/LogAttemptView.swift:91,217`  
   - `CheerStatsSoloFolder/Core/Data/Persistence.swift:87`  
   - **Impact:** Silent failures, data loss  
   - **Fix:** Show alert on save error

5. **Empty Info.plist**  
   - `CheerStatsSoloFolder/Info.plist`  
   - **Impact:** Missing required keys if app uses camera, location, etc.  
   - **Fix:** Add usage descriptions as needed

### Minor Issues [memory] [perf] [readability]

6. **print() statements instead of proper logging**  
   - `CheerStatsSoloFolder/Core/Data/Persistence.swift:37,43,62,81,88,90`  
   - `CheerStatsSoloFolder/Features/Skills/SkillListView.swift:55`  
   - `CheerStatsSoloFolder/Features/Logging/LogAttemptView.swift:97,220`  
   - **Fix:** Use `os.Logger` or structured logging framework

7. **Duplicate `outcomeColor` logic**  
   - `CheerStatsSoloFolder/Features/Dashboard/DashboardView.swift:125-132`  
   - `CheerStatsSoloFolder/Features/Skills/SkillListView.swift:191-198`  
   - **Fix:** Extract to `OutcomeColorHelper` utility

8. **Hard-coded strings (no localization)**  
   - Throughout all view files  
   - **Impact:** Cannot support multiple languages  
   - **Fix:** Use `String(localized:)` or `.strings` files

9. **Magic numbers in UI**  
   - `CheerStatsSoloFolder/Features/Logging/TactileButton.swift:17-18` (cornerRadius: 16, depth: 6)  
   - `CheerStatsSoloFolder/Features/Logging/NeonTallyView.swift:44` (Color RGB values)  
   - **Fix:** Extract to constants or design tokens

10. **No input validation on skill name length**  
    - `CheerStatsSoloFolder/Features/Logging/LogAttemptView.swift:79` (50 char limit is good, but no user feedback)  
    - **Fix:** Show warning if truncated

11. **Seeding runs synchronously on background context but no error propagation**  
    - `CheerStatsSoloFolder/Core/Data/Persistence.swift:25-40`  
    - **Impact:** Silent seed failures  
    - **Fix:** Add completion handler or error callback

### Nits [readability] [a11y] [arch]

12. **Zero accessibility labels**  
    - All views missing `.accessibilityLabel()`  
    - **Impact:** VoiceOver unusable  
    - **Fix:** Add labels to all interactive elements

13. **No Dynamic Type support**  
    - Font sizes are fixed  
    - **Impact:** Poor accessibility for vision-impaired users  
    - **Fix:** Use `.font(.body)` instead of fixed sizes

14. **NavigationView deprecated (use NavigationStack)**  
    - `CheerStatsSoloFolder/Features/Dashboard/DashboardView.swift:24`  
    - `CheerStatsSoloFolder/Features/Skills/SkillListView.swift:12`  
    - `CheerStatsSoloFolder/Features/Logging/LogAttemptView.swift:12`  
    - **Fix:** Replace with `NavigationStack` (iOS 16+)

15. **Missing preview providers for some views**  
    - `CheerStatsSoloFolder/Features/Dashboard/DashboardView.swift` (no preview)  
    - `CheerStatsSoloFolder/Features/Logging/LogAttemptView.swift` (no preview)  
    - **Fix:** Add `#Preview` macros

16. **No SwiftLint/SwiftFormat configuration**  
    - Missing code style enforcement  
    - **Fix:** Add `.swiftlint.yml` and `.swiftformat` configs

17. **Core Data model attributes are all optional**  
    - `CheerStatsSoloFolder/Core/Data/CheerStatsSolo.xcdatamodeld/.../contents`  
    - **Impact:** Potential nil crashes if not handled  
    - **Fix:** Make critical fields non-optional (id, name) or add validation

18. **No batch size optimization for large fetches**  
    - `CheerStatsSoloFolder/Features/Skills/SkillListView.swift:169` (has fetchBatchSize, good!)  
    - But `DashboardView` fetch requests don't specify batch size  
    - **Fix:** Add `fetchBatchSize = 20` to all fetch requests

---

## D) Dead/Unused/Redundant Code

### Files to Delete
- **None identified** - All files appear to be in use

### Symbols to Delete
- **None identified** - All symbols are referenced

### Duplications to Consolidate

1. **`outcomeColor` function** (2 instances)
   - **Keep:** Create `Core/Utilities/OutcomeColorHelper.swift`
   - **Delete:** Remove from `DashboardView.swift:125-132` and `SkillListView.swift:191-198`
   - **Refactor:** 
   ```swift
   // Core/Utilities/OutcomeColorHelper.swift
   enum OutcomeColorHelper {
       static func color(for outcome: String?) -> Color {
           switch outcome {
           case "Hit": return .green
           case "Bobble": return .yellow
           case "Athlete Fall", "Building Fall": return .red
           default: return .gray
           }
       }
   }
   ```

2. **Hard-coded outcome strings** (scattered)
   - **Keep:** Create `Core/Models/AttemptOutcome.swift` enum
   - **Refactor:** Replace string literals with enum cases

---

## E) Complexity Hotspots

### Top 10 Most Complex Functions/Types

1. **`MarkdownParser.parseSkills(from:level:)`**  
   - **File:** `CheerStatsSoloFolder/Core/Utilities/MarkdownParser.swift:37-86`  
   - **Complexity:** High (stateful parsing with multiple conditionals)  
   - **Refactor Plan:** 
     - Extract section parser to `parseSection(_:) -> Section?`
     - Extract skill line parser to `parseSkillLine(_:section:difficulty:) -> OfficialSkillParsed?`
     - Use enum for parsing state instead of multiple optionals

2. **`ActiveLoggingView.body`**  
   - **File:** `CheerStatsSoloFolder/Features/Logging/LogAttemptView.swift:109-171`  
   - **Complexity:** Medium-High (nested VStacks, calculations in body)  
   - **Refactor Plan:**
     - Extract `NeonTallyView` data calculation to `@State` computed properties
     - Move count queries to `onAppear` + async Task
     - Extract button section to `OutcomeButtonGroup` subview

3. **`PersistenceController.seedOfficialSkills(context:)`**  
   - **File:** `CheerStatsSoloFolder/Core/Data/Persistence.swift:42-92`  
   - **Complexity:** Medium (file I/O + parsing + Core Data)  
   - **Refactor Plan:**
     - Extract file loading to `loadSkillFile(_:level:) -> [OfficialSkillParsed]?`
     - Extract Core Data creation to `createSkills(_:in:)`
     - Add error handling with Result type

4. **`TactileButton.body`**  
   - **File:** `CheerStatsSoloFolder/Features/Logging/TactileButton.swift:22-85`  
   - **Complexity:** Medium (complex ZStack with multiple overlays)  
   - **Refactor Plan:**
     - Extract background layers to `TactileButtonBackground` view
     - Extract neon strip to `NeonIndicator` view
     - Move magic numbers to static constants

5. **`DashboardView.body`**  
   - **File:** `CheerStatsSoloFolder/Features/Dashboard/DashboardView.swift:23-123`  
   - **Complexity:** Medium (conditional rendering, nested ScrollViews)  
   - **Refactor Plan:**
     - Extract empty state to `DashboardEmptyState` view
     - Extract streaks section to `StreaksSection` view
     - Extract recent activity to `RecentActivitySection` view

6. **`SkillListView.body`**  
   - **File:** `CheerStatsSoloFolder/Features/Skills/SkillListView.swift:11-38`  
   - **Complexity:** Low-Medium (fetch in onAppear)  
   - **Refactor Plan:**
     - Move category fetch to `@State` with async update
     - Consider using `@FetchRequest` for categories if possible

7. **`OnboardingView.body`**  
   - **File:** `CheerStatsSoloFolder/Features/Onboarding/OnboardingView.swift:35-80`  
   - **Complexity:** Low-Medium (TabView + button logic)  
   - **Refactor Plan:**
     - Extract page content to separate view (already done with `OnboardingPageView`, good!)
     - Extract button to `OnboardingNavigationButton` view

8. **`NeonTallyView.body`**  
   - **File:** `CheerStatsSoloFolder/Features/Logging/NeonTallyView.swift:9-64`  
   - **Complexity:** Low-Medium (complex background styling)  
   - **Refactor Plan:**
     - Extract background to `NeonTallyBackground` view
     - Extract grid pattern to separate file if reused

9. **`SkillListContent.init`**  
   - **File:** `CheerStatsSoloFolder/Features/Skills/SkillListView.swift:63-82`  
   - **Complexity:** Medium (predicate building logic)  
   - **Refactor Plan:**
     - Extract predicate building to `SkillPredicateBuilder` utility
     - Use builder pattern for cleaner API

10. **`LogAttemptView.createAndSelectSkill(name:)`**  
    - **File:** `CheerStatsSoloFolder/Features/Logging/LogAttemptView.swift:72-99`  
    - **Complexity:** Low-Medium (validation + Core Data)  
    - **Refactor Plan:**
      - Extract validation to `SkillNameValidator`
      - Extract Core Data creation to `SkillRepository.create(name:category:difficulty:)`

---

## F) Test & CI Gaps

### Critical Behaviors Untested

1. **Core Data Persistence**
   - ❌ No test for corrupted store recovery
   - ❌ No test for seed data initialization
   - ❌ No test for skill creation
   - ❌ No test for attempt logging and streak calculation

2. **Business Logic**
   - ❌ No test for streak increment on "Hit"
   - ❌ No test for streak reset on "Bobble"/"Fall"
   - ❌ No test for "No-Throw" not affecting streak
   - ❌ No test for best streak update

3. **Markdown Parsing**
   - ❌ No test for `MarkdownParser.parseSkills`
   - ❌ No test for edge cases (empty files, malformed markdown)

4. **UI/View Logic**
   - ❌ No ViewInspector tests for SwiftUI views
   - ❌ No snapshot tests for visual regression
   - ❌ No accessibility tests

### Highest-ROI Tests to Add Next

**Priority 1: Core Data & Business Logic**
```swift
// CheerStatsSoloFolderTests/PersistenceControllerTests.swift
class PersistenceControllerTests: XCTestCase {
    func testPersistenceController_InitializesInMemoryStore() { }
    func testPersistenceController_HandlesCorruptedStore() { }
    func testPersistenceController_SeedsDataOnFirstLaunch() { }
}

// CheerStatsSoloFolderTests/SkillStreakTests.swift
class SkillStreakTests: XCTestCase {
    func testLogAttempt_Hit_IncrementsCurrentStreak() { }
    func testLogAttempt_Bobble_ResetsCurrentStreak() { }
    func testLogAttempt_NoThrow_DoesNotAffectStreak() { }
    func testLogAttempt_Hit_UpdatesBestStreakWhenExceeded() { }
}
```

**Priority 2: Markdown Parser**
```swift
// CheerStatsSoloFolderTests/MarkdownParserTests.swift
class MarkdownParserTests: XCTestCase {
    func testParseSkills_ValidMarkdown_ReturnsSkills() { }
    func testParseSkills_EmptyFile_ReturnsEmptyArray() { }
    func testParseSkills_MalformedMarkdown_HandlesGracefully() { }
}
```

**Priority 3: UI Components (ViewInspector)**
```swift
// CheerStatsSoloFolderTests/LogAttemptViewTests.swift
import ViewInspector
class LogAttemptViewTests: XCTestCase {
    func testLogAttemptView_DisplaysSkillSelection_WhenNoSkillSelected() throws { }
    func testLogAttemptView_DisplaysLoggingInterface_WhenSkillSelected() throws { }
}
```

**Test Target Setup:**
- Create `CheerStatsSoloFolderTests` target
- Add ViewInspector via SPM: `.package(url: "https://github.com/nalexn/ViewInspector", from: "0.9.0")`
- Configure test scheme to run on CI

---

## G) Dependency & Config Risks

### SPM Packages
- **Current:** No SPM dependencies detected
- **Risk:** Low (no external dependencies to audit)
- **Recommendation:** Add ViewInspector for testing, consider adding SwiftLint as build tool

### Build Configuration Issues

1. **Invalid Deployment Target**
   - **File:** `project.pbxproj:258,316`
   - **Issue:** `IPHONEOS_DEPLOYMENT_TARGET = 26.2` (doesn't exist)
   - **Fix:** Change to `16.0` or `17.0`

2. **Missing Warnings as Errors**
   - **Issue:** Warnings not treated as errors
   - **Fix:** Add `SWIFT_TREAT_WARNINGS_AS_ERRORS = YES` to build settings

3. **No SwiftLint Integration**
   - **Issue:** No code style enforcement
   - **Fix:** Add SwiftLint build phase script:
   ```bash
   if which swiftlint > /dev/null; then
     swiftlint
   else
     echo "warning: SwiftLint not installed"
   fi
   ```

### Entitlements
- **Current:** No entitlements file detected
- **Risk:** Low (app doesn't appear to use restricted APIs)
- **Recommendation:** Add entitlements file if app expands to use iCloud, push notifications, etc.

### Info.plist
- **Current:** Empty (`<dict/>`)
- **Risk:** Medium (missing usage descriptions if app uses camera, location, etc.)
- **Fix:** Add keys as needed:
  ```xml
  <key>NSCameraUsageDescription</key>
  <string>We need camera access to...</string>
  ```

### Missing Tooling Configs

1. **No `.swiftlint.yml`**
   - **Recommendation:** Add with rules:
   ```yaml
   disabled_rules:
     - trailing_whitespace
   opt_in_rules:
     - empty_count
     - force_unwrapping
   line_length: 120
   ```

2. **No `.swiftformat`**
   - **Recommendation:** Add SwiftFormat config for consistent formatting

3. **No CI/CD Configuration**
   - **Recommendation:** Add GitHub Actions workflow for:
     - Running tests
     - SwiftLint checks
     - Build verification

---

## Summary Statistics

- **Total Swift Files:** 13
- **Lines of Code:** ~1,200 (estimated)
- **Test Coverage:** 0%
- **Major Issues:** 5
- **Minor Issues:** 8
- **Nits:** 7
- **Complexity Hotspots:** 10
- **Dead Code:** 0 files, 0 symbols
- **Duplications:** 2 (outcomeColor logic)

---

## Recommended Action Plan

### Week 1: Critical Fixes
1. ✅ Fix deployment target (2 min)
2. ✅ Replace fatalError with error handling (15 min)
3. ✅ Add error UI for save failures (30 min)
4. ✅ Move count queries out of view body (45 min)

### Week 2: Quality Improvements
5. ✅ Extract duplicate outcomeColor logic (10 min)
6. ✅ Add accessibility labels (2 hours)
7. ✅ Replace NavigationView with NavigationStack (1 hour)
8. ✅ Add proper logging (1 hour)

### Week 3: Testing Infrastructure
9. ✅ Create test target
10. ✅ Add ViewInspector dependency
11. ✅ Write core business logic tests (4 hours)
12. ✅ Write MarkdownParser tests (2 hours)

### Week 4: Polish
13. ✅ Add SwiftLint configuration
14. ✅ Add localization support
15. ✅ Add preview providers
16. ✅ Refactor complexity hotspots

---

**Report End**


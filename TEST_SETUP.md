# Test Target Setup Instructions

## Fixing "No such module 'XCTest'" Error

The `StreakEngineTests.swift` file is currently in the main app folder but needs to be in a **Test Target** to access the `XCTest` framework.

### Quick Fix (Exclude from Main Target)

1. Open Xcode
2. Select your project in the navigator
3. Select the **CheerStatsSoloFolder** target (main app)
4. Go to **Build Phases** → **Compile Sources**
5. Find `StreakEngineTests.swift` in the list
6. Click the **"-"** button to remove it from this target
7. The error should disappear

### Proper Setup (Create Test Target)

1. In Xcode, select your project in the navigator
2. Click the **"+"** button at the bottom of the targets list
3. Choose **"Unit Testing Bundle"**
4. Name it **"CheerStatsSoloFolderTests"** (or similar)
5. Make sure it targets iOS (same as your app)
6. Click **Finish**

7. Add the test file to the new target:
   - Select `Tests/StreakEngineTests.swift` in the navigator
   - Open the **File Inspector** (right panel)
   - Under **Target Membership**, check the box for your new test target
   - Uncheck the box for the main app target (CheerStatsSoloFolder)

8. Make sure the test target can access your app code:
   - Select the test target
   - Go to **Build Settings**
   - Search for **"Import Paths"** or **"Swift Compiler - Search Paths"**
   - Ensure it can find the CheerStatsSoloFolder module

### Verify Setup

1. In Xcode, press **Cmd+U** to run tests
2. Or use the Test Navigator (Cmd+6) to see your tests
3. The tests should compile and run without errors

### Alternative: Move Test File

If you prefer, you can also move the test file to a separate test target folder structure, but the above method (excluding from main target, including in test target) is the standard approach.


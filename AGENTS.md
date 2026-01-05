# AGENTS.md

This file contains guidelines and commands for agentic coding agents working in this repository.

## Project Overview

This is a multi-component cheerleading skills tracking project with three main parts:
- **iOS Swift App** (`CheerStatsSoloFolder/`) - Native iOS app using SwiftUI and Core Data
- **Python Data Pipeline** (`pipeline/`) - ETL pipeline using SQLAlchemy and pandas
- **Web App** (`app.js`, `index.html`, `styles.css`) - Tamagotchi-style game for stunt groups

## Build/Test Commands

### iOS Swift App
```bash
# Build the iOS app
xcodebuild -project CheerStatsSoloFolder.xcodeproj -scheme CheerStatsSoloFolder -configuration Debug build

# Build for release
xcodebuild -project CheerStatsSoloFolder.xcodeproj -scheme CheerStatsSoloFolder -configuration Release build

# Run tests (if test targets exist)
xcodebuild test -project CheerStatsSoloFolder.xcodeproj -scheme CheerStatsSoloFolder -destination 'platform=iOS Simulator,name=iPhone 15'

# Open in Xcode
open CheerStatsSoloFolder.xcodeproj
```

### Python Pipeline
```bash
# Install dependencies
pip install -r pipeline/requirements.txt

# Run the full pipeline
cd pipeline && python main.py

# Run pipeline once (immediate execution)
cd pipeline && python main.py --now

# Run all tests
cd pipeline && python -m pytest tests/

# Run specific test file
cd pipeline && python -m pytest tests/test_integration.py

# Run specific test function
cd pipeline && python -m pytest tests/test_streak.py::test_skill_get_streak_multi_user

# Run tests with coverage
cd pipeline && python -m pytest --cov=pipeline tests/
```

### Web App
```bash
# Serve locally (no build process required)
python -m http.server 8000

# Or with Node.js
npx serve . --port 8000
```

## Code Style Guidelines

### Swift (iOS App)
- **Language**: Swift 5.0+ with modern concurrency
- **Architecture**: MVVM with SwiftUI
- **Naming**: Apple conventions - camelCase for properties, PascalCase for types
- **File Organization**: Feature-based structure under `Features/`
- **UI**: SwiftUI with `#Preview` for components
- **Data**: Core Data with `@FetchRequest`, `NSManagedObject` models
- **Imports**: Group standard library, third-party, and local modules separately

```swift
// Example structure
import SwiftUI
import CoreData

struct FeatureView: View {
    @FetchRequest(...) private var items: FetchedResults<Item>
    
    var body: some View {
        // UI implementation
    }
}

#Preview {
    FeatureView()
}
```

### Python (Pipeline)
- **Style**: PEP 8 compliant
- **Type Hints**: Required for all function signatures
- **Documentation**: Docstrings for classes and public methods
- **Error Handling**: Structured exception handling with logging
- **Database**: SQLAlchemy ORM with context managers for sessions
- **Testing**: pytest with fixtures for database setup

```python
# Example structure
from typing import List, Optional
import logging
from sqlalchemy.orm import Session

logger = logging.getLogger(__name__)

class ExampleClass:
    def method_name(self, param: str) -> Optional[str]:
        """Method description."""
        try:
            # Implementation
            return result
        except Exception as e:
            logger.error(f"Operation failed: {e}")
            return None
```

### JavaScript (Web App)
- **Style**: Modern ES6+ with class-based architecture
- **Modules**: No build system - single file structure
- **Events**: Event-driven UI updates with delegation
- **Storage**: localStorage for persistence
- **CSS**: Custom properties for theming, glass morphism design

```javascript
// Example structure
class ExampleClass {
    constructor() {
        this.property = value;
    }
    
    methodName() {
        // Implementation
    }
}
```

## Project Structure

```
CheerStatsSoloFolder/
├── CheerStatsSoloFolder/           # iOS App
│   ├── App/                        # App entry point
│   ├── Core/
│   │   ├── Data/
│   │   │   ├── Models/             # Core Data models
│   │   │   └── Persistence.swift
│   │   └── Utilities/
│   ├── Features/                   # Feature modules
│   │   ├── Dashboard/
│   │   ├── Logging/
│   │   ├── Onboarding/
│   │   └── Skills/
│   └── Resources/
│       └── OfficialScoring/        # Markdown skill definitions
├── pipeline/                       # Python Pipeline
│   ├── main.py                     # Entry point & scheduler
│   ├── models.py                   # Database models
│   ├── ingestor.py                 # Data ingestion
│   ├── transformer.py              # Data transformation
│   ├── loader.py                   # Data loading
│   ├── reporter.py                 # Reporting
│   ├── requirements.txt            # Dependencies
│   └── tests/                      # Test suite
├── app.js                          # Web App main
├── index.html                      # Web App UI
└── styles.css                      # Web App styles
```

## Development Workflow

1. **iOS Development**: Use Xcode, test on simulator
2. **Pipeline Development**: Use virtual environment, run tests frequently
3. **Web Development**: Static files, serve locally during development
4. **Database**: SQLite for both iOS and Python components

## Testing Guidelines

### Python Tests
- Use pytest fixtures for database setup
- Test with in-memory SQLite (`sqlite:///:memory:`)
- Mock external dependencies
- Aim for high test coverage on business logic

### iOS Tests
- Use XCTest framework
- Test Core Data models and business logic
- UI tests for critical user flows

## Key Dependencies

- **iOS**: SwiftUI, Core Data, Swift 5.0
- **Python**: pandas, SQLAlchemy, APScheduler, pytest, requests
- **Web**: Vanilla JavaScript, CSS3, HTML5

## Environment Variables

- `DB_URL`: Database connection string (default: sqlite:///cheer_stats.db)
- `SCHEDULE_TIME`: Pipeline execution time (default: 02:00)
- `TIMEZONE`: Scheduler timezone (default: America/Los_Angeles)

## Common Patterns

### Database Sessions (Python)
```python
# Always use context managers
with SessionLocal() as session:
    # Database operations
    session.commit()
```

### Core Data Fetching (Swift)
```swift
@FetchRequest(
    sortDescriptors: [NSSortDescriptor(keyPath: \Item.timestamp, ascending: true)],
    animation: .default)
private var items: FetchedResults<Item>
```

### Error Handling
- Log errors with context
- Fail gracefully with user-friendly messages
- Use structured error types where appropriate

## Security Notes

- Never commit secrets or API keys
- Use environment variables for configuration
- Validate all user inputs
- Sanitize data before database operations
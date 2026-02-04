# CheerStatsSolo

Individual athlete skill tracker.

## Components

- iOS app (SwiftUI + Core Data)
- Python ETL pipeline (SQLAlchemy + pandas)
- Web app (vanilla JS)

## Quick Start

### iOS build (command line)

```bash
cd CheerStatsSoloFolder
xcodebuild -project CheerStatsSoloFolder.xcodeproj -scheme CheerStatsSoloFolder -configuration Debug build
```

### Python pipeline

```bash
cd CheerStatsSoloFolder/pipeline
python -m pytest tests/
```

Run a one-off pipeline execution:

```bash
cd CheerStatsSoloFolder/pipeline
python main.py --now
```

### Web app

```bash
cd CheerStatsSoloFolder
python -m http.server 8000
```

## Environment

Pipeline configuration uses environment variables:

- `DB_URL` (default: `sqlite:///cheer_stats.db`)
- `SCHEDULE_TIME` (default: `02:00`)
- `TIMEZONE` (default: `America/Los_Angeles`)

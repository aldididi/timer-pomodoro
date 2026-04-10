# Pomodoro macOS

Native menu-bar-first Pomodoro timer for macOS, rebuilt from the attached PRD.

## Features

- Focus + break cycle with 3 phases:
  - Focus (default 25m)
  - Short Break (default 5m)
  - Long Break (default 15m, every 4th completed focus)
- Wall-clock timer engine with 0.5s updates for drift-resistant timing.
- Main window controls:
  - Start/Pause (Space shortcut)
  - Reset / Stop (task-aware behavior)
  - Skip phase
  - Phase picker
  - Duration controls
  - Task input + analytics view
- Menu bar experience:
  - Live status text while running
  - Popover with quick controls
  - Sound toggle
- Local session tracking + analytics:
  - Stored in `UserDefaults`
  - Today summary
  - Task chips
  - History grouped by day
- Local notifications:
  - Phase completion alerts
  - Break-end category with `START_SESSION` action
- Optional completion sound (`Funk`) when enabled.

## Tech Stack

- SwiftUI
- AppKit
- Combine
- Foundation
- UserNotifications

## Requirements

- macOS 13+
- Xcode 15+ (recommended)

## Project Structure

- `Timer-Pomodoro/` app source files
  - `Models/` domain models
  - `ViewModels/` timer and app state logic
  - `Services/` notifications, sound, persistence
- `Timer-Pomodoro.xcodeproj/` Xcode project
- `PRD.md` product requirements reference

## Run Locally

1. Open project:
   - `open "Timer-Pomodoro.xcodeproj"`
2. Select scheme:
   - `Timer-Pomodoro`
3. Build and run from Xcode.

Or build from terminal:

```bash
xcodebuild -project "Timer-Pomodoro.xcodeproj" \
  -scheme "Timer-Pomodoro" \
  -configuration Debug \
  -destination "platform=macOS" \
  build
```

## App Behavior Notes

- App is configured as menu-bar-first (`LSUIElement = YES`), so it does not use a dock-first workflow.
- Settings and sessions are stored locally via `UserDefaults` (no cloud sync).

## Bundle Metadata

- Bundle Identifier: `com.aldididi.pomodoro`
- Version: `1.0`
- Build: `1`


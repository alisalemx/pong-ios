# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

A single-player Pong game for iOS, built in SwiftUI. Landscape-only (you on the right, AI on the left). First to 11 wins; the ball accelerates as a rally goes on. No third-party dependencies — pure SwiftUI + UIKit/AVFoundation.

## Commands

There is no test target, lint config, or package manifest — this is a plain Xcode project. Develop in Xcode (open `Pong.xcodeproj`, ⌘R), or from the CLI:

```bash
# Build for simulator
xcodebuild -project Pong.xcodeproj -scheme Pong \
  -destination 'platform=iOS Simulator,name=iPhone 16' build

# Boot a simulator, install, and launch
xcrun simctl boot "iPhone 16"
xcrun simctl install booted <path-to-Pong.app>   # from the build output dir
xcrun simctl launch booted com.alisalem.Pong
```

Build settings of note: iOS 17.0 deployment target, Swift 5.0, universal (iPhone + iPad), landscape orientations only, bundle id `com.alisalem.Pong`.

Note: the `build/` directory is gitignored build output — don't edit anything under `build/`.

## Architecture

The whole game is ~7 small files under `Pong/`. The core split is **rendering (SwiftUI, declarative) vs. simulation (the view model, imperative game loop)**:

- `GameViewModel.swift` — the heart of the app. Holds all game state and runs the physics/AI/scoring simulation. It owns three collaborators (`DisplayLink`, `SoundPlayer`, `Haptics`) and exposes render state via `@Published` properties. A `Phase` enum (`menu`/`playing`/`gameOver`) is the central state machine.
- `GameView.swift` — observes the view model and draws the court, paddles, ball, scoreboard, and the menu / game-over overlays. Pure presentation: it reads published state and forwards drag input back to the view model. Overlays and `PrimaryButton` are private structs in this file.
- `DisplayLink.swift` — `CADisplayLink` wrapper that calls back each frame with a **clamped delta-time** (capped at 1/20s to prevent a huge physics jump after returning from background). The view model must call `stop()` to break the run-loop retain.
- `SoundPlayer.swift` — generates blips **procedurally** (no audio files) via `AVAudioEngine`, played through a 6-node pool so rapid hits overlap. Uses the `.ambient` category, so it mixes with other audio and respects the silent switch.
- `Haptics.swift`, `Theme.swift`, `PongApp.swift` — UIKit haptics, colors/fonts, app entry point.

### Key invariants and patterns

- **Everything runs on the main thread.** The simulation is driven by `DisplayLink` on the main run loop, so all state mutation already happens on main — no locking needed.
- **The game loop is `GameViewModel.tick(_:)`.** It branches on `serveTimer` (brief pre-serve pause where paddles move but the ball waits at center) then runs `updatePlayerPaddle` → `updateAI` → `moveBall`.
- **Ball movement sub-steps** (`moveBall`) so the ball can never tunnel through a paddle at high speed; collision resolution (`resolveCollisions`) returns `true` to break the sub-step loop when a point ends.
- **Layout is size-derived, not hardcoded.** `configure(size:)` is called on first layout and on every rotation/size change; paddle height, ball/paddle speeds, and positions are all computed from the play-field size. Paddle positions are re-clamped on resize.
- **Lifecycle:** `GameView` wires `scenePhase` → `resume()`/`pause()` and `onDisappear` → `teardown()`. The view model pauses the loop (and audio) on background and resumes on foreground.

### Tuning the feel

Gameplay tunables live at the top of `GameViewModel.swift` and inside a few methods (per the README):
- `winningScore` (default 11), `ballSpeedsUp` (rally acceleration toggle)
- `baseSpeed` / `maxSpeed` in `configure(size:)` — ball pace
- `aiMax` in `updateAI` — AI difficulty (tracking speed sits just under ball speed, so the AI gets beatable as rallies speed up)
- bounce angle in `bounce(off:goingRight:)`, serve timing/angle in `beginServe` / `launchServe`

# Pong

A clean, minimal single-player Pong for iOS, built in SwiftUI.

- **Mode:** you vs. a computer opponent
- **Layout:** landscape — your paddle is on the right, the AI on the left
- **Controls:** drag anywhere on screen to move your paddle
- **Rules:** first to **11** wins; the ball speeds up as a rally goes on
- **Feel:** procedural sound effects + haptic feedback

## Run it

1. Open `Pong.xcodeproj` in Xcode.
2. Pick an iPhone simulator (or your device) and press **⌘R**.

> The app is locked to landscape. On a real device, sound respects the silent switch
> (it uses the `.ambient` audio category) and mixes with other audio.

## Project layout

| File | Responsibility |
|------|----------------|
| `PongApp.swift` | App entry point |
| `GameView.swift` | SwiftUI rendering: court, paddles, ball, scoreboard, menu/game-over overlays |
| `GameViewModel.swift` | Game state + physics + AI + scoring (the game loop) |
| `DisplayLink.swift` | `CADisplayLink` wrapper driving the loop |
| `SoundPlayer.swift` | Procedurally generated blips via `AVAudioEngine` |
| `Haptics.swift` | UIKit haptic feedback |
| `Theme.swift` | Colors and fonts |

## Tweak it

Most of the feel lives at the top of `GameViewModel.swift`:

- `winningScore` — points needed to win (default `11`)
- `ballSpeedsUp` — toggle rally acceleration
- `baseSpeed` / `maxSpeed` (in `configure`) — ball pace
- `aiMax` (in `updateAI`) — AI difficulty

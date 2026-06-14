import SwiftUI

struct GameView: View {
    @StateObject private var game = GameViewModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            GeometryReader { geo in
                let size = geo.size
                ZStack {
                    centerLine(size: size)
                    scoreboard(size: size)

                    aiPaddle
                    playerPaddle
                    ballView

                    // Capture drags anywhere on the field while playing.
                    if game.phase == .playing {
                        Color.clear
                            .contentShape(Rectangle())
                            .gesture(
                                DragGesture(minimumDistance: 0)
                                    .onChanged { game.dragChanged(toY: $0.location.y) }
                                    .onEnded { _ in game.dragEnded() }
                            )
                    }

                    if game.phase == .menu {
                        MenuOverlay(onStart: game.startGame)
                            .transition(.opacity)
                    }
                    if game.phase == .gameOver {
                        GameOverOverlay(
                            playerWon: game.winnerIsPlayer,
                            playerScore: game.playerScore,
                            aiScore: game.aiScore,
                            onReplay: game.startGame
                        )
                        .transition(.opacity)
                    }
                }
                .animation(.easeInOut(duration: 0.25), value: game.phase)
                .onAppear { game.configure(size: size) }
                .onChange(of: size) { _, newSize in game.configure(size: newSize) }
            }
        }
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active: game.resume()
            case .inactive, .background: game.pause()
            @unknown default: break
            }
        }
        .onDisappear { game.teardown() }
    }

    // MARK: - Court pieces

    private func centerLine(size: CGSize) -> some View {
        CenterLine()
            .stroke(Theme.centerLine, style: StrokeStyle(lineWidth: 4, lineCap: .round, dash: [3, 16]))
            .frame(width: size.width, height: size.height)
            .position(x: size.width / 2, y: size.height / 2)
            .allowsHitTesting(false)
    }

    private func scoreboard(size: CGSize) -> some View {
        ZStack {
            Text("\(game.aiScore)")
                .foregroundStyle(Theme.slate.opacity(0.12))
                .position(x: size.width * 0.30, y: size.height * 0.22)
            Text("\(game.playerScore)")
                .foregroundStyle(Theme.accent.opacity(0.18))
                .position(x: size.width * 0.70, y: size.height * 0.22)
        }
        .font(.rounded(96, weight: .heavy))
        .allowsHitTesting(false)
    }

    private var playerPaddle: some View {
        paddleShape
            .fill(Theme.accent)
            .frame(width: game.paddleWidth, height: game.paddleHeight)
            .shadow(color: Theme.accent.opacity(0.35), radius: 8, y: 2)
            .position(x: game.playerPaddleX, y: game.playerPaddleY)
            .allowsHitTesting(false)
    }

    private var aiPaddle: some View {
        paddleShape
            .fill(Theme.slate)
            .frame(width: game.paddleWidth, height: game.paddleHeight)
            .shadow(color: Theme.slate.opacity(0.25), radius: 8, y: 2)
            .position(x: game.aiPaddleX, y: game.aiPaddleY)
            .allowsHitTesting(false)
    }

    private var ballView: some View {
        Circle()
            .fill(Theme.slate)
            .frame(width: game.ballRadius * 2, height: game.ballRadius * 2)
            .shadow(color: Theme.slate.opacity(0.25), radius: 6, y: 2)
            .position(x: game.ball.x, y: game.ball.y)
            .allowsHitTesting(false)
    }

    private var paddleShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: game.paddleWidth / 2, style: .continuous)
    }
}

// MARK: - Shapes

private struct CenterLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        return path
    }
}

// MARK: - Overlays

private struct MenuOverlay: View {
    let onStart: () -> Void

    var body: some View {
        ZStack {
            Theme.backgroundTop.opacity(0.72).ignoresSafeArea()
            VStack(spacing: 18) {
                Text("PONG")
                    .font(.rounded(76, weight: .heavy))
                    .foregroundStyle(Theme.slate)
                    .tracking(4)
                Text("First to \(11) wins")
                    .font(.rounded(17, weight: .medium))
                    .foregroundStyle(Theme.mutedText)
                PrimaryButton(title: "Tap to Play", action: onStart)
                    .padding(.top, 12)
                Text("Drag anywhere to move your paddle")
                    .font(.rounded(13, weight: .medium))
                    .foregroundStyle(Theme.mutedText.opacity(0.8))
                    .padding(.top, 4)
            }
        }
    }
}

private struct GameOverOverlay: View {
    let playerWon: Bool
    let playerScore: Int
    let aiScore: Int
    let onReplay: () -> Void

    var body: some View {
        ZStack {
            Theme.backgroundTop.opacity(0.82).ignoresSafeArea()
            VStack(spacing: 16) {
                Text(playerWon ? "You Win!" : "You Lose")
                    .font(.rounded(60, weight: .heavy))
                    .foregroundStyle(playerWon ? Theme.accent : Theme.slate)
                Text("\(playerScore) – \(aiScore)")
                    .font(.rounded(28, weight: .bold))
                    .foregroundStyle(Theme.mutedText)
                PrimaryButton(title: "Play Again", action: onReplay)
                    .padding(.top, 12)
            }
        }
    }
}

private struct PrimaryButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.rounded(22, weight: .bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 40)
                .padding(.vertical, 16)
                .background(Capsule().fill(Theme.accent))
                .shadow(color: Theme.accent.opacity(0.4), radius: 12, y: 4)
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    GameView()
}

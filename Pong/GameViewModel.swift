import SwiftUI
import Combine

/// Holds all game state and runs the simulation. Driven by a `DisplayLink` on the main
/// run loop, so all mutation happens on the main thread.
final class GameViewModel: ObservableObject {
    enum Phase { case menu, playing, gameOver }

    // MARK: - Published render state
    @Published var phase: Phase = .menu
    @Published var ball: CGPoint = .zero
    @Published var playerPaddleY: CGFloat = 0   // right paddle (you)
    @Published var aiPaddleY: CGFloat = 0       // left paddle (computer)
    @Published var playerScore = 0
    @Published var aiScore = 0
    @Published var winnerIsPlayer = false

    // MARK: - Feature toggles
    let winningScore = 11
    let ballSpeedsUp = true
    var soundEnabled = true { didSet { sound.enabled = soundEnabled } }
    var hapticsEnabled = true { didSet { haptics.enabled = hapticsEnabled } }

    // MARK: - Layout (derived from the play-field size)
    private(set) var size: CGSize = .zero
    var paddleWidth: CGFloat { 14 }
    var paddleHeight: CGFloat { max(72, size.height * 0.18) }
    var ballRadius: CGFloat { 9 }
    private var paddleInset: CGFloat { 30 }
    var playerPaddleX: CGFloat { size.width - paddleInset } // right edge
    var aiPaddleX: CGFloat { paddleInset }                  // left edge

    // MARK: - Physics
    private var ballVel: CGVector = .zero
    private var ballSpeed: CGFloat = 0
    private var baseSpeed: CGFloat = 0
    private var maxSpeed: CGFloat = 0
    private var serveTimer: Double = 0
    private var serveTowardPlayer = false
    private var playerTargetY: CGFloat?
    private var aiError: CGFloat = 0

    // MARK: - Collaborators
    private let link = DisplayLink()
    private let sound = SoundPlayer()
    private let haptics = Haptics()

    init() {
        link.onFrame = { [weak self] dt in self?.tick(dt) }
    }

    // MARK: - Setup

    /// Called when the play-field size becomes known or changes (rotation, first layout).
    func configure(size: CGSize) {
        let firstLayout = self.size == .zero
        self.size = size
        baseSpeed = size.width * 0.55
        maxSpeed = size.width * 1.25
        if firstLayout {
            playerPaddleY = size.height / 2
            aiPaddleY = size.height / 2
            ball = CGPoint(x: size.width / 2, y: size.height / 2)
        } else {
            playerPaddleY = clampPaddle(playerPaddleY)
            aiPaddleY = clampPaddle(aiPaddleY)
        }
    }

    // MARK: - Game control

    func startGame() {
        playerScore = 0
        aiScore = 0
        playerTargetY = nil
        sound.start()
        haptics.prepare()
        beginServe(towardPlayer: Bool.random())
        phase = .playing
        link.start()
    }

    func pause() { link.stop() }

    func resume() {
        guard phase == .playing else { return }
        sound.start()
        link.start()
    }

    func teardown() {
        link.stop()
        sound.stop()
    }

    // MARK: - Input

    func dragChanged(toY y: CGFloat) { playerTargetY = y }
    func dragEnded() { playerTargetY = nil }

    // MARK: - Simulation

    private func tick(_ dt: Double) {
        guard phase == .playing else { return }
        let dtf = CGFloat(dt)

        // Brief pause before each serve: paddles still move, ball waits at center.
        if serveTimer > 0 {
            serveTimer -= dt
            updatePlayerPaddle()
            updateAI(dtf)
            if serveTimer <= 0 { launchServe() }
            return
        }

        updatePlayerPaddle()
        updateAI(dtf)
        moveBall(dtf)
    }

    private func updatePlayerPaddle() {
        if let target = playerTargetY {
            playerPaddleY = clampPaddle(target)
        }
    }

    private func updateAI(_ dt: CGFloat) {
        // Tracking speed sits just under the ball's speed, so the AI stays competitive
        // early but starts to miss once the rally — and the ball — gets fast.
        let aiMax = ballSpeed * 0.85 + size.height * 0.12
        let target: CGFloat = ballVel.dx < 0 ? ball.y + aiError : size.height / 2
        let delta = target - aiPaddleY
        let step = max(-aiMax * dt, min(aiMax * dt, delta))
        aiPaddleY = clampPaddle(aiPaddleY + step)
    }

    private func moveBall(_ dt: CGFloat) {
        // Sub-step so the ball can never tunnel through a paddle at high speed.
        let distance = hypot(ballVel.dx * dt, ballVel.dy * dt)
        let maxStep = min(paddleWidth, ballRadius) * 0.9
        let steps = max(1, Int(ceil(distance / maxStep)))
        let subDt = dt / CGFloat(steps)
        for _ in 0..<steps {
            ball.x += ballVel.dx * subDt
            ball.y += ballVel.dy * subDt
            if resolveCollisions() { break } // a point ended the rally
        }
    }

    /// Handles wall bounces, paddle bounces, and scoring. Returns `true` if a point was scored.
    private func resolveCollisions() -> Bool {
        // Top / bottom walls
        if ball.y - ballRadius < 0 {
            ball.y = ballRadius
            ballVel.dy = abs(ballVel.dy)
            sound.play(.wall); haptics.wall()
        } else if ball.y + ballRadius > size.height {
            ball.y = size.height - ballRadius
            ballVel.dy = -abs(ballVel.dy)
            sound.play(.wall); haptics.wall()
        }

        let half = paddleHeight / 2

        // Player paddle (right), only while the ball travels right
        if ballVel.dx > 0 {
            let face = playerPaddleX - paddleWidth / 2
            if ball.x + ballRadius >= face, ball.x + ballRadius <= face + paddleWidth + ballRadius,
               abs(ball.y - playerPaddleY) <= half + ballRadius {
                ball.x = face - ballRadius
                bounce(off: playerPaddleY, goingRight: false)
                aiError = CGFloat.random(in: -half * 0.6 ... half * 0.6)
            }
        }

        // AI paddle (left), only while the ball travels left
        if ballVel.dx < 0 {
            let face = aiPaddleX + paddleWidth / 2
            if ball.x - ballRadius <= face, ball.x - ballRadius >= face - paddleWidth - ballRadius,
               abs(ball.y - aiPaddleY) <= half + ballRadius {
                ball.x = face + ballRadius
                bounce(off: aiPaddleY, goingRight: true)
            }
        }

        // Scoring
        if ball.x < -ballRadius {
            score(playerScored: true)
            return true
        } else if ball.x > size.width + ballRadius {
            score(playerScored: false)
            return true
        }
        return false
    }

    private func bounce(off paddleY: CGFloat, goingRight: Bool) {
        let half = paddleHeight / 2
        let offset = (ball.y - paddleY) / half          // -1 (top) ... 1 (bottom)
        let angle = offset * 1.0                         // up to ~57° off horizontal
        if ballSpeedsUp {
            ballSpeed = min(maxSpeed, ballSpeed * 1.06)
        }
        let dirX: CGFloat = goingRight ? 1 : -1
        ballVel = CGVector(dx: cos(angle) * dirX, dy: sin(angle))
        normalizeVelocity()
        sound.play(.paddle); haptics.paddle()
    }

    private func score(playerScored: Bool) {
        if playerScored { playerScore += 1 } else { aiScore += 1 }
        sound.play(.score); haptics.score()

        if playerScore >= winningScore || aiScore >= winningScore {
            winnerIsPlayer = playerScore > aiScore
            phase = .gameOver
            ballVel = .zero
            link.stop()
            sound.play(.win); haptics.win()
            return
        }
        // The player who lost the point receives the next serve.
        beginServe(towardPlayer: !playerScored)
    }

    // MARK: - Serving

    private func beginServe(towardPlayer: Bool) {
        ball = CGPoint(x: size.width / 2, y: size.height / 2)
        ballVel = .zero
        ballSpeed = baseSpeed
        serveTimer = 0.7
        serveTowardPlayer = towardPlayer
    }

    private func launchServe() {
        let angle = CGFloat.random(in: -0.5 ... 0.5)
        let dirX: CGFloat = serveTowardPlayer ? 1 : -1
        ballVel = CGVector(dx: cos(angle) * dirX, dy: sin(angle))
        aiError = CGFloat.random(in: -paddleHeight * 0.3 ... paddleHeight * 0.3)
        normalizeVelocity()
    }

    // MARK: - Helpers

    private func normalizeVelocity() {
        let mag = sqrt(ballVel.dx * ballVel.dx + ballVel.dy * ballVel.dy)
        guard mag > 0 else { return }
        ballVel.dx = ballVel.dx / mag * ballSpeed
        ballVel.dy = ballVel.dy / mag * ballSpeed
    }

    private func clampPaddle(_ y: CGFloat) -> CGFloat {
        let half = paddleHeight / 2
        return min(max(y, half), size.height - half)
    }
}

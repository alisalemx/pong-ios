import QuartzCore

/// A thin wrapper around `CADisplayLink` that delivers a clamped delta-time each frame.
/// The owner is responsible for calling `stop()` (done in the view model) to break the
/// retain held by the run loop.
final class DisplayLink {
    private var link: CADisplayLink?
    private var lastTimestamp: CFTimeInterval = 0

    /// Called every frame with the elapsed time since the previous frame (seconds).
    var onFrame: ((Double) -> Void)?

    func start() {
        stop()
        lastTimestamp = 0
        let link = CADisplayLink(target: self, selector: #selector(step(_:)))
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    func stop() {
        link?.invalidate()
        link = nil
    }

    @objc private func step(_ link: CADisplayLink) {
        // Skip the first tick so we have a baseline timestamp.
        if lastTimestamp == 0 {
            lastTimestamp = link.timestamp
            return
        }
        let dt = link.timestamp - lastTimestamp
        lastTimestamp = link.timestamp
        // Clamp to avoid a huge physics jump after a stall (e.g. returning from background).
        onFrame?(min(dt, 1.0 / 20.0))
    }

    deinit { stop() }
}

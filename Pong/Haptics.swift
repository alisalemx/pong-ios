import UIKit

/// Light wrapper over UIKit feedback generators. No-ops on devices without haptics
/// (and on the Simulator), so it is always safe to call.
final class Haptics {
    var enabled = true

    private let light = UIImpactFeedbackGenerator(style: .light)
    private let rigid = UIImpactFeedbackGenerator(style: .rigid)
    private let notify = UINotificationFeedbackGenerator()

    func prepare() {
        light.prepare()
        rigid.prepare()
        notify.prepare()
    }

    func paddle() {
        guard enabled else { return }
        rigid.impactOccurred(intensity: 0.7)
        rigid.prepare()
    }

    func wall() {
        guard enabled else { return }
        light.impactOccurred(intensity: 0.5)
        light.prepare()
    }

    func score() {
        guard enabled else { return }
        notify.notificationOccurred(.warning)
        notify.prepare()
    }

    func win() {
        guard enabled else { return }
        notify.notificationOccurred(.success)
    }
}

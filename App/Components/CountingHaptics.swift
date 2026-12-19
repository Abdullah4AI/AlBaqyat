import UIKit

/// Describes one accepted count action. AppStore never plays feedback itself,
/// so restoring progress or changing preferences cannot trigger a vibration.
enum CounterFeedback: Equatable {
    case increment
    case completion
}

@MainActor
struct CountingHaptics {
    private let emit: (CounterFeedback) -> Void

    init(emit: @escaping (CounterFeedback) -> Void) {
        self.emit = emit
    }

    // UIKit handles supported hardware and system feedback availability.
    // A simulator or an iPad without haptic hardware does not simulate vibration.
    static let system: CountingHaptics = {
        let light = UIImpactFeedbackGenerator(style: .light)
        let success = UINotificationFeedbackGenerator()
        return CountingHaptics { event in
            switch event {
            case .increment: light.impactOccurred()
            case .completion: success.notificationOccurred(.success)
            }
        }
    }()

    func play(_ event: CounterFeedback?, enabled: Bool) {
        guard enabled, let event else { return }
        emit(event)
    }
}

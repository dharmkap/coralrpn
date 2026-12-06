import UIKit
import AudioToolbox

@MainActor
final class FeedbackService {
    static let shared = FeedbackService()

    private let lightImpact = UIImpactFeedbackGenerator(style: .light)
    private let mediumImpact = UIImpactFeedbackGenerator(style: .medium)
    private let rigidImpact = UIImpactFeedbackGenerator(style: .rigid)

    enum Kind {
        case digit
        case action
        case primary
        case error
    }

    func trigger(_ kind: Kind, haptics: Bool, sound: Bool) {
        if haptics {
            switch kind {
            case .digit:
                lightImpact.impactOccurred()
            case .action:
                mediumImpact.impactOccurred(intensity: 0.7)
            case .primary:
                mediumImpact.impactOccurred(intensity: 1.0)
            case .error:
                rigidImpact.impactOccurred()
            }
        }
        if sound {
            AudioServicesPlaySystemSound(1104)
        }
    }
}

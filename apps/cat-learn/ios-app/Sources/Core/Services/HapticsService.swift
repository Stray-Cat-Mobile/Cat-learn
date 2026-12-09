// Port of src/utils/haptics.ts
// Evidence: apps/Cat-learn/src/utils/haptics.ts

import Foundation
#if canImport(UIKit)
import UIKit
#endif

public enum HapticsService {
    // Port of triggerHaptic (src/utils/haptics.ts L12-21)
    public static func trigger(_ style: HapticStyle = .light, enabled: Bool = true) {
        guard enabled else { return }
        #if canImport(UIKit)
        DispatchQueue.main.async {
            switch style {
            case .selection:
                let generator = UISelectionFeedbackGenerator()
                generator.prepare()
                generator.selectionChanged()
            case .light:
                let generator = UIImpactFeedbackGenerator(style: .light)
                generator.prepare()
                generator.impactOccurred()
            case .medium:
                let generator = UIImpactFeedbackGenerator(style: .medium)
                generator.prepare()
                generator.impactOccurred()
            case .success:
                let generator = UINotificationFeedbackGenerator()
                generator.prepare()
                generator.notificationOccurred(.success)
            case .warning:
                let generator = UINotificationFeedbackGenerator()
                generator.prepare()
                generator.notificationOccurred(.warning)
            case .error:
                let generator = UINotificationFeedbackGenerator()
                generator.prepare()
                generator.notificationOccurred(.error)
            }
        }
        #endif
    }
}

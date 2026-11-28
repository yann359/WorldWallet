import SwiftUI

enum MotionTokens {
    static let response = 0.34
    static let damping = 0.86
    static let quick = 0.18
}
enum MotionSystem {
    static func spring(_ reduced: Bool) -> Animation? {
        reduced ? nil : .interactiveSpring(response: MotionTokens.response, dampingFraction: MotionTokens.damping)
    }
    static func fade(_ reduced: Bool) -> Animation? { reduced ? nil : .easeOut(duration: MotionTokens.quick) }
}

struct TactileStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduced
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduced ? 0.975 : 1)
            .opacity(configuration.isPressed ? 0.82 : 1)
            .animation(MotionSystem.spring(reduced), value: configuration.isPressed)
    }
}
enum HapticManager {
    static func success(_ enabled: Bool) -> SensoryFeedback? { enabled ? .success : nil }
    static func error(_ enabled: Bool) -> SensoryFeedback? { enabled ? .error : nil }
}

extension View {
    @ViewBuilder func tabArrival(_ selection: Int, reduced: Bool) -> some View {
        if reduced { self } else {
            keyframeAnimator(initialValue: 1.0, trigger: selection) { content, opacity in
                content.opacity(opacity)
            } keyframes: { _ in
                KeyframeTrack(\.self) {
                    MoveKeyframe(0.92)
                    LinearKeyframe(1.0, duration: MotionTokens.quick)
                }
            }
        }
    }

    @ViewBuilder func walletSource(_ id: UUID, in namespace: Namespace.ID, reduced: Bool) -> some View {
        if #available(iOS 18, *), !reduced { matchedTransitionSource(id: id, in: namespace) } else { self }
    }
    @ViewBuilder func walletTransition(_ id: UUID, in namespace: Namespace.ID, reduced: Bool) -> some View {
        if #available(iOS 18, *), !reduced {
            navigationTransition(.zoom(sourceID: id, in: namespace))
        } else { self }
    }
}

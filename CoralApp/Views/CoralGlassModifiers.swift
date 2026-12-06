import SwiftUI

extension View {
    /// Applies native iOS 26+ Liquid Glass when available, falling back to `.ultraThinMaterial`
    /// with a subtle specular hairline rim on iOS 17–25.
    @ViewBuilder
    func coralGlass<S: InsettableShape>(
        tint: Color? = nil,
        in shape: S,
        interactive: Bool = false
    ) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            if let tint {
                if interactive {
                    self.glassEffect(.regular.tint(tint).interactive(), in: shape)
                } else {
                    self.glassEffect(.regular.tint(tint), in: shape)
                }
            } else {
                if interactive {
                    self.glassEffect(.regular.interactive(), in: shape)
                } else {
                    self.glassEffect(.regular, in: shape)
                }
            }
        } else {
            fallbackGlass(tint: tint, in: shape)
        }
        #else
        fallbackGlass(tint: tint, in: shape)
        #endif
    }

    private func fallbackGlass<S: InsettableShape>(tint: Color?, in shape: S) -> some View {
        self
            .background {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    if let tint {
                        shape.fill(tint.opacity(0.28))
                    }
                }
            }
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.32), Color.white.opacity(0.06)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 0.75
                )
            )
    }
}

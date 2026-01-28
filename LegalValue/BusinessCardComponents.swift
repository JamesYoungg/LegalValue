import SwiftUI

struct GildedShimmer: ViewModifier {
    @State private var phase: CGFloat = 0
    var isActive: Bool
    
    func body(content: Content) -> some View {
        if !isActive { return AnyView(content) }
        return AnyView(
            content
                .overlay(
                    GeometryReader { geo in
                        LinearGradient(
                            gradient: Gradient(stops: [
                                .init(color: .clear, location: 0),
                                .init(color: .white.opacity(0.1), location: 0.3),
                                .init(color: .white.opacity(0.7), location: 0.5),
                                .init(color: .white.opacity(0.1), location: 0.7),
                                .init(color: .clear, location: 1)
                            ]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        .rotationEffect(.degrees(30))
                        .offset(x: -geo.size.width + (geo.size.width * 2 * phase))
                        .onAppear {
                            withAnimation(Animation.linear(duration: 3).repeatForever(autoreverses: false)) {
                                phase = 1
                            }
                        }
                    }
                )
                .mask(content)
        )
    }
}

extension View {
    func applyGildedEffect(if active: Bool) -> some View {
        self.modifier(GildedShimmer(isActive: active))
    }
}

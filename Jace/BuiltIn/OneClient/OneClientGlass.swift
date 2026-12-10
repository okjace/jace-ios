import SwiftUI

/// Liquid Glass on iOS 26 and later; frosted material on older iPhones.
extension View {
    func oneClientGlass(cornerRadius: CGFloat = 22, tint: Color? = nil, interactive: Bool = false) -> some View {
        modifier(OneClientGlass(shape: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous), tint: tint, interactive: interactive))
    }

    func oneClientGlassCapsule(tint: Color? = nil, interactive: Bool = false) -> some View {
        modifier(OneClientGlass(shape: Capsule(), tint: tint, interactive: interactive))
    }
}

private struct OneClientGlass<S: Shape>: ViewModifier {
    let shape: S
    let tint: Color?
    let interactive: Bool

    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            content.glassEffect(glass, in: shape)
        } else {
            fallback(content)
        }
        #else
        fallback(content)
        #endif
    }

    #if compiler(>=6.2)
    @available(iOS 26.0, *)
    private var glass: Glass {
        var glass = Glass.regular
        if let tint { glass = glass.tint(tint.opacity(0.35)) }
        if interactive { glass = glass.interactive() }
        return glass
    }
    #endif

    private func fallback(_ content: Content) -> some View {
        content
            .background {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    if let tint { shape.fill(tint.opacity(0.18)) }
                }
            }
            .overlay { shape.stroke(.white.opacity(0.16), lineWidth: 0.8) }
            .shadow(color: .black.opacity(0.25), radius: 12, y: 6)
    }
}

/// Groups glass shapes so they blend into each other on iOS 26.
struct OneClientGlassGroup<Content: View>: View {
    var spacing: CGFloat = 14
    @ViewBuilder var content: () -> Content

    var body: some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) { content() }
        } else {
            content()
        }
        #else
        content()
        #endif
    }
}

/// The OneClient backdrop: night sky over grass, so the glass has something to bend.
struct OneClientBackdrop: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.05, green: 0.09, blue: 0.16), Color(red: 0.06, green: 0.20, blue: 0.17), Color(red: 0.08, green: 0.30, blue: 0.16)],
                startPoint: .top, endPoint: .bottom
            )
            Circle()
                .fill(Color(red: 0.25, green: 0.85, blue: 0.55).opacity(0.35))
                .frame(width: 340).blur(radius: 90)
                .offset(x: -130, y: -260)
            Circle()
                .fill(Color(red: 0.35, green: 0.45, blue: 1.0).opacity(0.30))
                .frame(width: 300).blur(radius: 90)
                .offset(x: 150, y: 60)
            Circle()
                .fill(Color(red: 1.0, green: 0.65, blue: 0.25).opacity(0.18))
                .frame(width: 260).blur(radius: 80)
                .offset(x: -90, y: 380)
        }
        .ignoresSafeArea()
    }
}

/// A round button with an SF Symbol, on glass.
struct GlassIconButton: View {
    let symbol: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
        }
        .buttonStyle(.plain)
        .oneClientGlassCapsule(interactive: true)
        .accessibilityLabel(label)
    }
}

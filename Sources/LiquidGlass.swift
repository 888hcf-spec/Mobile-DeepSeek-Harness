// 原生 API 为核心，不依赖第三方 UI 库。
import SwiftUI

/// 全 App 统一用苹果液态玻璃风格：iOS 26+ 用 glassEffect，旧版用 ultraThinMaterial 兜底。
/// 折射、反光、边缘高光、悬浮、流畅动画，不是单纯毛玻璃。
public struct LiquidGlassModifier: ViewModifier {
    public var cornerRadius: CGFloat = 20
    public func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(.regular.tint(.white.opacity(0.08)), in: RoundedRectangle(cornerRadius: cornerRadius))
        } else {
            content.background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius))
        }
    }
}

public struct LiquidGlassCapsuleModifier: ViewModifier {
    public func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(.regular.tint(.white.opacity(0.10)), in: Capsule())
        } else {
            content.background(.ultraThinMaterial, in: Capsule())
        }
    }
}

public extension View {
    func liquidGlass(cornerRadius: CGFloat = 20) -> some View { modifier(LiquidGlassModifier(cornerRadius: cornerRadius)) }
    func liquidGlassCapsule() -> some View { modifier(LiquidGlassCapsuleModifier()) }
}

public struct GlassButtonStyle: ButtonStyle {
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 16).padding(.vertical, 10)
            .liquidGlassCapsule()
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

public struct GlassCard<Content: View>: View {
    let content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }
    public var body: some View { content.padding(16).liquidGlass() }
}

public struct GlassTabBar<Content: View>: View {
    let content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }
    public var body: some View {
        HStack { content }
            .padding(.horizontal, 20).padding(.vertical, 12)
            .liquidGlassCapsule()
            .padding(.horizontal, 16).padding(.bottom, 8)
    }
}

public struct GlassNavBar: View {
    let title: String
    public init(_ title: String) { self.title = title }
    public var body: some View {
        Text(title).font(.headline)
            .padding(.horizontal, 18).padding(.vertical, 8)
            .liquidGlassCapsule()
    }
}

public struct GlassSearchBar: View {
    @Binding var text: String
    public init(text: Binding<String>) { _text = text }
    public var body: some View {
        HStack {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("搜索", text: $text)
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .liquidGlassCapsule()
    }
}

public struct GlassSheet<Content: View>: View {
    public var title: String
    public var onClose: () -> Void
    public var content: Content
    public init(title: String, onClose: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.title = title
        self.onClose = onClose
        self.content = content()
    }
    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(title).font(.headline)
                Spacer()
                Button(action: onClose) { Image(systemName: "xmark.circle.fill") }.buttonStyle(GlassButtonStyle())
            }
            content
        }
        .padding()
        .liquidGlass(cornerRadius: 24)
    }
}

public struct GlassButton: View {
    public var title: String
    public var action: () -> Void
    public init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }
    public var body: some View {
        Button(title, action: action).buttonStyle(GlassButtonStyle())
    }
}

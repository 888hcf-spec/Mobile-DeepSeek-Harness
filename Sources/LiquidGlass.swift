// 原生 API 为核心，不依赖第三方 UI 库。
// 设计 token 见 DESIGN.md「设计来源：Apple DESIGN.md」一节：
// Apple token 为底，液态玻璃风格保留，不做成纯扁平的 Apple 网页风。
import SwiftUI
import UIKit

/// Apple DESIGN.md 的 token（只取 token，不照搬网页版）。
/// 颜色、圆角、间距、字体全部集中在这里，聊天、任务、设置三页共用。
public enum AppleToken {
    // MARK: - 颜色
    /// 只有一个蓝色，所有可点元素都用它；不要第二个品牌色。
    public static let actionBlue = Color(red: 0.0, green: 102.0 / 255.0, blue: 204.0 / 255.0) // #0066cc
    public static let focusBlue = Color(red: 0.0, green: 113.0 / 255.0, blue: 227.0 / 255.0) // #0071e3
    public static let skyBlue = Color(red: 41.0 / 255.0, green: 151.0 / 255.0, blue: 255.0 / 255.0) // #2997ff，深色面上用
    /// 画布白 #ffffff；深色下是深面 #2a2a2c，卡片在深色下仍是玻璃而不是刺眼的白块。
    public static let white = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(red: 42.0 / 255.0, green: 42.0 / 255.0, blue: 44.0 / 255.0, alpha: 1.0) : .white
    })
    /// 羊皮纸 #f5f5f7，App 画布底色；深色下是纯黑，液态玻璃的折射和边缘高光在深色下也好看。
    public static let canvas = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark ? .black : UIColor(red: 245.0 / 255.0, green: 245.0 / 255.0, blue: 247.0 / 255.0, alpha: 1.0)
    })
    /// 珍珠 #fafafc，次按钮底色；深色下是深面 #252527。
    public static let pearl = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(red: 37.0 / 255.0, green: 37.0 / 255.0, blue: 39.0 / 255.0, alpha: 1.0) : UIColor(red: 250.0 / 255.0, green: 250.0 / 255.0, blue: 252.0 / 255.0, alpha: 1.0)
    })
    /// 近黑墨 #1d1d1f；深色下是白色，文字在深色画布上依然可读。
    public static let ink = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark ? .white : UIColor(red: 29.0 / 255.0, green: 29.0 / 255.0, blue: 31.0 / 255.0, alpha: 1.0)
    })
    public static let darkSurface1 = Color(red: 39.0 / 255.0, green: 39.0 / 255.0, blue: 41.0 / 255.0) // #272729
    public static let darkSurface2 = Color(red: 42.0 / 255.0, green: 42.0 / 255.0, blue: 44.0 / 255.0) // #2a2a2c
    public static let darkSurface3 = Color(red: 37.0 / 255.0, green: 37.0 / 255.0, blue: 39.0 / 255.0) // #252527
    public static let secondaryText = Color(red: 122.0 / 255.0, green: 122.0 / 255.0, blue: 122.0 / 255.0) // 文字次要 #7a7a7a
    public static let separator = Color(red: 240.0 / 255.0, green: 240.0 / 255.0, blue: 240.0 / 255.0) // 分隔线 #f0f0f0
    public static let hairline = Color(red: 224.0 / 255.0, green: 224.0 / 255.0, blue: 224.0 / 255.0) // 细线 #e0e0e0

    // MARK: - 圆角：0 / 5 / 8 / 11 / 18 / 胶囊
    public static let radius0: CGFloat = 0
    public static let radiusXS: CGFloat = 5
    public static let radiusSM: CGFloat = 8
    public static let radiusMD: CGFloat = 11
    public static let radiusLG: CGFloat = 18

    // MARK: - 间距：4 / 8 / 12 / 17 / 24 / 32 / 48 / 80
    public static let spacing4: CGFloat = 4
    public static let spacing8: CGFloat = 8
    public static let spacing12: CGFloat = 12
    public static let spacing17: CGFloat = 17
    public static let spacing24: CGFloat = 24
    public static let spacing32: CGFloat = 32
    public static let spacing48: CGFloat = 48
    public static let spacing80: CGFloat = 80

    // MARK: - 字体：系统字体 .system，不引入外部字体文件
    // 网页 56px 大标题 / 40px 标题 / 17px 正文，按 iOS 比例换算为 34 / 28 / 17pt。
    public static let displayTitleFont = Font.system(size: 34, weight: .semibold, design: .default)
    public static let titleFont = Font.system(size: 28, weight: .semibold, design: .default)
    public static let headlineFont = Font.system(size: 17, weight: .semibold, design: .default)
    public static let bodyFont = Font.system(size: 17, weight: .regular, design: .default)
    public static let footnoteFont = Font.system(size: 13, weight: .regular, design: .default)
    public static let captionFont = Font.system(size: 12, weight: .regular, design: .default)
}

/// 玻璃表面的柔和反光：只做玻璃本身的反光，不是装饰性渐变。
/// 配合 glassEffect 自带的折射和边缘高光，像苹果原生液态玻璃那样。
/// 反光只装饰，不占触摸：盖在按钮、输入框、Tab 栏上的反光层不得挡住点按。
private struct GlassSheen<ShapeType: Shape>: View {
    let shape: ShapeType

    var body: some View {
        LinearGradient(
            stops: [
                .init(color: .white.opacity(0.22), location: 0),
                .init(color: .white.opacity(0.05), location: 0.45),
                .init(color: .white.opacity(0.0), location: 1)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .clipShape(shape)
        .allowsHitTesting(false)
    }
}

/// 全 App 统一用苹果液态玻璃风格：iOS 26+ 用 glassEffect，旧版用 ultraThinMaterial 兜底。
/// 折射、反光、边缘高光、悬浮、流畅动画，不是单纯毛玻璃。
/// chrome 上不加阴影，不加装饰性渐变。描边和高光层不占触摸。
public struct LiquidGlassModifier: ViewModifier {
    public var cornerRadius: CGFloat = AppleToken.radiusLG
    public init(cornerRadius: CGFloat = AppleToken.radiusLG) { self.cornerRadius = cornerRadius }

    public func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius)
        if #available(iOS 26.0, *) {
            content
                .glassEffect(.regular.tint(.white.opacity(0.08)), in: shape)
                .overlay(shape.stroke(.white.opacity(0.35), lineWidth: 0.5).allowsHitTesting(false))
                .overlay(GlassSheen(shape: shape))
        } else {
            content
                .background(.ultraThinMaterial, in: shape)
                .background(AppleToken.white.opacity(0.55), in: shape)
                .overlay(shape.stroke(.white.opacity(0.35), lineWidth: 0.5).allowsHitTesting(false))
                .overlay(GlassSheen(shape: shape))
        }
    }
}

public struct LiquidGlassCapsuleModifier: ViewModifier {
    public init() {}

    public func body(content: Content) -> some View {
        let shape = Capsule()
        if #available(iOS 26.0, *) {
            content
                .glassEffect(.regular.tint(.white.opacity(0.08)), in: shape)
                .overlay(shape.stroke(.white.opacity(0.35), lineWidth: 0.5).allowsHitTesting(false))
                .overlay(GlassSheen(shape: shape))
        } else {
            content
                .background(.ultraThinMaterial, in: shape)
                .background(AppleToken.white.opacity(0.55), in: shape)
                .overlay(shape.stroke(.white.opacity(0.35), lineWidth: 0.5).allowsHitTesting(false))
                .overlay(GlassSheen(shape: shape))
        }
    }
}

/// 小鲸鱼圆盘：液态玻璃圆盘，不是纯灰圆盘。
/// iOS 26+ 用更亮的 glass tint，旧版在 ultraThinMaterial 后面垫一层白底，
/// 再加更亮的边缘高光（白 0.6），让圆盘在 #f5f5f7 画布上仍有折射和边缘高光。
public struct LiquidGlassCircleModifier: ViewModifier {
    public init() {}

    public func body(content: Content) -> some View {
        let shape = Circle()
        if #available(iOS 26.0, *) {
            content
                .glassEffect(.regular.tint(.white.opacity(0.18)), in: shape)
                .overlay(shape.stroke(.white.opacity(0.6), lineWidth: 0.5).allowsHitTesting(false))
                .overlay(GlassSheen(shape: shape))
        } else {
            content
                .background(.ultraThinMaterial, in: shape)
                .background(AppleToken.white.opacity(0.55), in: shape)
                .overlay(shape.stroke(.white.opacity(0.6), lineWidth: 0.5).allowsHitTesting(false))
                .overlay(GlassSheen(shape: shape))
        }
    }
}

public extension View {
    func liquidGlass(cornerRadius: CGFloat = AppleToken.radiusLG) -> some View {
        modifier(LiquidGlassModifier(cornerRadius: cornerRadius))
    }
    func liquidGlassCapsule() -> some View {
        modifier(LiquidGlassCapsuleModifier())
    }
    func liquidGlassCircle() -> some View {
        modifier(LiquidGlassCircleModifier())
    }
    /// App 画布底色：羊皮纸 #f5f5f7，深色下为纯黑。
    func appleCanvasBackground() -> some View {
        background(AppleToken.canvas)
    }
    /// 标题字距收紧（网页 -0.28px）。
    func appleTitleTracking() -> some View {
        tracking(-0.28)
    }
    /// 正文字距收紧（网页 -0.374px）。
    func appleBodyTracking() -> some View {
        tracking(-0.374)
    }
}

/// 苹果液态玻璃风格的主按钮：蓝色，胶囊。
public struct ApplePrimaryButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        let label = configuration.label
            .font(AppleToken.headlineFont)
            .foregroundStyle(.white)
            .padding(.horizontal, AppleToken.spacing24)
            .padding(.vertical, AppleToken.spacing12)
        Group {
            if #available(iOS 26.0, *) {
                label.glassEffect(.regular.tint(AppleToken.actionBlue.opacity(0.9)), in: Capsule())
            } else {
                label.background(AppleToken.actionBlue, in: Capsule())
            }
        }
        .overlay(Capsule().stroke(.white.opacity(0.35), lineWidth: 0.5).allowsHitTesting(false))
        .overlay(GlassSheen(shape: Capsule()))
        .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// 苹果液态玻璃风格的次按钮：珍珠白底，细线描边。
public struct AppleSecondaryButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        let label = configuration.label
            .font(AppleToken.bodyFont)
            .foregroundStyle(AppleToken.ink)
            .padding(.horizontal, AppleToken.spacing17)
            .padding(.vertical, AppleToken.spacing12)
        Group {
            if #available(iOS 26.0, *) {
                label.glassEffect(.regular.tint(.white.opacity(0.85)), in: Capsule())
            } else {
                label.background(AppleToken.pearl, in: Capsule())
            }
        }
        .overlay(Capsule().stroke(AppleToken.hairline, lineWidth: 0.5).allowsHitTesting(false))
        .overlay(GlassSheen(shape: Capsule()))
        .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// 液态玻璃风格的通用按钮：胶囊形液态玻璃，不是纯灰圆角矩形。
public struct GlassButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(AppleToken.bodyFont)
            .foregroundStyle(AppleToken.ink)
            .padding(.horizontal, AppleToken.spacing17)
            .padding(.vertical, AppleToken.spacing12)
            .liquidGlassCapsule()
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// 卡片：液态玻璃圆角矩形，不是纯白圆角矩形。
public struct GlassCard<Content: View>: View {
    let content: Content

    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        content
            .padding(AppleToken.spacing17)
            .foregroundStyle(AppleToken.ink)
            .liquidGlass(cornerRadius: AppleToken.radiusLG)
    }
}

/// 底部 Tab 栏：液态玻璃胶囊。内容由调用方提供（聊天 / 任务 / 设置）。
public struct GlassTabBar<Content: View>: View {
    let content: Content

    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        HStack { content }
            .padding(.horizontal, AppleToken.spacing24)
            .padding(.vertical, AppleToken.spacing12)
            .liquidGlassCapsule()
            .padding(.horizontal, AppleToken.spacing17)
            .padding(.bottom, AppleToken.spacing8)
    }
}

/// 导航栏：液态玻璃胶囊。
public struct GlassNavBar: View {
    let title: String

    public init(title: String) { self.title = title }

    public var body: some View {
        Text(title)
            .font(AppleToken.headlineFont)
            .appleTitleTracking()
            .foregroundStyle(AppleToken.ink)
            .padding(.horizontal, AppleToken.spacing17)
            .padding(.vertical, AppleToken.spacing8)
            .liquidGlassCapsule()
    }
}

/// 搜索框：白底 + 墨色图标和墨色文字，不再是浅灰玻璃上配浅灰字。
/// 注意：聊天页已不再用搜索框（原来 searchText 从未被用来过滤），保留此组件供以后用。
public struct GlassSearchBar: View {
    @Binding var text: String

    public init(text: Binding<String>) { self._text = text }

    public var body: some View {
        HStack(spacing: AppleToken.spacing8) {
            Image(systemName: "magnifyingglass").foregroundStyle(AppleToken.ink)
            TextField("搜索", text: $text)
                .font(AppleToken.bodyFont)
                .foregroundStyle(AppleToken.ink)
        }
        .padding(.horizontal, AppleToken.spacing17)
        .padding(.vertical, AppleToken.spacing12)
        .background(AppleToken.white.opacity(0.92), in: Capsule())
        .liquidGlassCapsule()
    }
}

/// 底部弹窗：液态玻璃大圆角矩形，标题 + 关闭按钮 + 内容。
public struct GlassSheet<Content: View>: View {
    let title: String
    let onClose: () -> Void
    let content: Content

    public init(title: String, onClose: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.title = title
        self.onClose = onClose
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: AppleToken.spacing12) {
            HStack {
                Text(title).font(AppleToken.headlineFont).foregroundStyle(AppleToken.ink)
                Spacer()
                Button(action: onClose) { Image(systemName: "xmark.circle.fill") }
                    .buttonStyle(AppleSecondaryButtonStyle())
            }
            content
        }
        .padding(AppleToken.spacing17)
        .liquidGlass(cornerRadius: AppleToken.radiusLG)
    }
}

/// 按钮：三种风格。
/// primary 蓝色胶囊，secondary 珍珠白底，glass 液态玻璃胶囊。
public struct GlassButton: View {
    public enum Kind {
        case primary
        case secondary
        case glass
    }

    let title: String
    let kind: Kind
    let action: () -> Void

    public init(_ title: String, kind: Kind = .primary, action: @escaping () -> Void) {
        self.title = title
        self.kind = kind
        self.action = action
    }

    public var body: some View {
        switch kind {
        case .primary:
            Button(title, action: action).buttonStyle(ApplePrimaryButtonStyle())
        case .secondary:
            Button(title, action: action).buttonStyle(AppleSecondaryButtonStyle())
        case .glass:
            Button(title, action: action).buttonStyle(GlassButtonStyle())
        }
    }
}

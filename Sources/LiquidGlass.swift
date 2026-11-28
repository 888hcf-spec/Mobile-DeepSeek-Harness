// 原生 API 为核心，不依赖第三方 UI 库。
// 液态玻璃做法只按 Apple 官方文档《将 Liquid Glass 应用于自定义视图》：
// https://developer.apple.com/cn/documentation/swiftui/applying-liquid-glass-to-custom-views
// 要点：glassEffect(_:in:) 是唯一入口，默认 Glass.regular、默认形状是 Capsule；
// 大组件用 .rect(cornerRadius:) 而不用 Capsule/Circle；tint 只用来突显；
// 只有要响应触摸/指针的自定义组件才加 .interactive()；
// 多个玻璃效果放进一个 GlassEffectContainer(spacing: 与布局间距相同)，让形状融合与变形；
// 过渡用 glassEffectID(_:in:) + glassEffectTransition(.matchedGeometry)；
// glassEffect 放在影响外观的其他修饰符之后；不要每处都建容器、不要滥用效果。
// 本文件已删掉之前自绘的假玻璃：GlassSheen 高光层、白色描边 overlay、
// ultraThinMaterial 回退。玻璃的折射与高光由 glassEffect 本身提供，不再手绘。
// 要求 iOS 26（project.yml 的部署目标已是 26.0），不再写 #available 回退。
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

// MARK: - 液态玻璃修饰器（只用官方 glassEffect）

/// 卡片、面板、输入框：大组件用圆角矩形，不用 Capsule/Circle。
/// 不加 tint、不加 interactive——静态面板不需要触摸响应。
public struct LiquidGlassModifier: ViewModifier {
    public let cornerRadius: CGFloat
    public let tint: Color?
    public init(cornerRadius: CGFloat = AppleToken.radiusLG, tint: Color? = nil) {
        self.cornerRadius = cornerRadius
        self.tint = tint
    }
    public func body(content: Content) -> some View {
        let glass: Glass = tint.map { .regular.tint($0) } ?? .regular
        // 按文档：glassEffect 放在影响外观的其他修饰符之后，这里是最后一步。
        content.glassEffect(glass, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}

/// 按钮、胶囊药丸：默认形状就是 Capsule，加 .interactive()，与标准玻璃按钮的响应一致。
public struct LiquidGlassCapsuleModifier: ViewModifier {
    public init() {}
    public func body(content: Content) -> some View {
        content.glassEffect(.regular.interactive(), in: Capsule())
    }
}

/// 圆形图标按钮、小鲸鱼圆盘：Circle 形状，加 .interactive()。
public struct LiquidGlassCircleModifier: ViewModifier {
    public init() {}
    public func body(content: Content) -> some View {
        content.glassEffect(.regular.interactive(), in: Circle())
    }
}

public extension View {
    /// 大组件玻璃：卡片、面板、输入框、导航栏、侧边栏。默认圆角 18。
    func liquidGlass(cornerRadius: CGFloat = AppleToken.radiusLG, tint: Color? = nil) -> some View {
        modifier(LiquidGlassModifier(cornerRadius: cornerRadius, tint: tint))
    }
    /// 与 liquidGlass 相同语义的卡片别名，调用处读起来更明确。
    func liquidGlassCard(cornerRadius: CGFloat = AppleToken.radiusLG) -> some View {
        modifier(LiquidGlassModifier(cornerRadius: cornerRadius))
    }
    /// 胶囊按钮/药丸（可交互）。
    func liquidGlassCapsule() -> some View {
        modifier(LiquidGlassCapsuleModifier())
    }
    /// 圆形按钮/圆盘（可交互）。
    func liquidGlassCircle() -> some View {
        modifier(LiquidGlassCircleModifier())
    }
    /// App 画布底色：羊皮纸 #f5f5f7，深色下为纯黑。
    func appleCanvasBackground() -> some View {
        background(AppleToken.canvas)
    }
    /// 标题字距紧缩（网页 -0.28px）。
    func appleTitleTracking() -> some View {
        tracking(-0.28)
    }
    /// 正文字距紧缩（网页 -0.374px）。
    func appleBodyTracking() -> some View {
        tracking(-0.374)
    }
}

// MARK: - 按钮样式（只用官方玻璃 + tint，不再手绘描边/高光）

/// 苹果液态玻璃风格的主按钮：蓝色，胶囊。
/// tint 用来突显（文档做法），interactive 给出与标准玻璃按钮相同的按压响应。
public struct ApplePrimaryButtonStyle: ButtonStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(AppleToken.headlineFont)
            .foregroundStyle(.white)
            .padding(.horizontal, AppleToken.spacing24)
            .padding(.vertical, AppleToken.spacing12)
            .glassEffect(.regular.tint(AppleToken.actionBlue).interactive(), in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// 苹果液态玻璃风格的次按钮：珍珠白底，细线描边。
public struct AppleSecondaryButtonStyle: ButtonStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(AppleToken.bodyFont)
            .foregroundStyle(AppleToken.ink)
            .padding(.horizontal, AppleToken.spacing17)
            .padding(.vertical, AppleToken.spacing12)
            .glassEffect(.regular.tint(AppleToken.pearl).interactive(), in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// 底部液态玻璃标签栏容器：把一组标签按钮放进一个 GlassEffectContainer，
/// 选中药丸用 glassEffectID + glassEffectTransition(.matchedGeometry) 在按钮之间变形移动。
/// 悬浮胶囊：真玻璃圆角矩形外壳（不是不透明通栏，没有分隔线），内容区底部由 ContentView 的 overlay + 透明占位留出高度。
/// DESIGN.md 里计划的 GlassTabBar 一直未实现，DSHiOSApp.swift 在用它，之前编不过，这里按文档做法补上。
public struct GlassTabBar<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        HStack(spacing: 0) {
            GlassEffectContainer(spacing: 0) { HStack(spacing: 0) {
                content
            }
        }
        }.padding(4)
        .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

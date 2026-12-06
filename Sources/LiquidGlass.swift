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
// v0.1.6：圆角全部加大——卡片 24、选中小块 18、导航栏与输入栏用胶囊，
// 不再有 5 / 8 / 11 / 14 的小圆角；参考 Claude 录屏的深色悬浮胶囊做法。
import SwiftUI
import UIKit

/// Apple DESIGN.md 的 token（只取 token，不照搬网页版）。
/// 颜色、圆角、间距、字体全部集中在这里，聊天、任务、配对、设置四页共用。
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
    // MARK: - 圆角：v0.1.6 起全部用苹果同款大圆角，不再用小圆角
    // 卡片 24、选中小块 18、弹窗 28；输入栏与导航栏用胶囊（全圆角）。
    public static let radius0: CGFloat = 0
    public static let radiusXS: CGFloat = 12
    public static let radiusSM: CGFloat = 18
    public static let radiusMD: CGFloat = 24
    public static let radiusLG: CGFloat = 24
    /// 卡片、气泡、弹窗统一圆角。
    public static let radiusCard: CGFloat = 24
    /// 导航栏 / 分段控件里选中项背后的小块圆角（Claude 录屏里约 18）。
    public static let radiusSelected: CGFloat = 18
    /// 弹窗、附件菜单等大面板圆角。
    public static let radiusSheet: CGFloat = 28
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
    /// 大组件玻璃：卡片、面板、输入框、导航栏、侧边栏。默认圆角 24。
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
/// 悬浮胶囊：照 Claude 录屏，是一整条深色液态玻璃大胶囊（Capsule，不是圆角矩形通栏，
/// 没有分隔线），悬浮在内容上方；选中项背后另有一块更深色的圆角 18 小块，
/// 由各 tabButton 自己的 glassEffectID 滑块画出来，不是整个胶囊变色。
/// 内容区底部由 ContentView 的 overlay + 透明占位留出高度。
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
        }.padding(6)
        .glassEffect(.regular.interactive(), in: Capsule())
    }
}

// MARK: - v0.1.8 新增可复用玻璃组件
// 全应用统一升级：玻璃卡片、玻璃胶囊、玻璃小按钮、玻璃输入框、玻璃加载提示。
// 全部只用原生 glassEffect（iOS 26），只在玻璃不合适的地方用 ultraThinMaterial，
// 不手绘假玻璃、不引第三方模糊库。按压缩放反馈统一用 spring(0.3 / 0.7)。

/// 玻璃卡片容器：内容 + 玻璃圆角矩形。调用处在内容里自己加 padding。
/// 用于配对页头、限制说明、设置分组等大面板；不要玻璃套玻璃。
public struct GlassCard<Content: View>: View {
    public let cornerRadius: CGFloat
    private let content: Content

    public init(cornerRadius: CGFloat = AppleToken.radiusCard, @ViewBuilder content: () -> Content) {
        self.cornerRadius = cornerRadius
        self.content = content()
    }

    public var body: some View {
        content
            .liquidGlass(cornerRadius: cornerRadius)
    }
}

/// 玻璃胶囊药丸：短文本 + 着色玻璃胶囊。用于状态标签（配对步骤状态等），
/// 颜色本身就是状态信号，所以用 tint 着色；静态标签不加 .interactive()。
public struct GlassPill: View {
    public let text: String
    public let tint: Color

    public init(text: String, tint: Color) {
        self.text = text
        self.tint = tint
    }

    public var body: some View {
        Text(text)
            .font(AppleToken.footnoteFont)
            .fontWeight(.semibold)
            .foregroundStyle(tint)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .glassEffect(.regular.tint(tint.opacity(0.25)), in: Capsule())
    }
}

/// 玻璃小按钮样式：卡片内的小操作按钮（手动确认 / 取消确认等），
/// 紧凑尺寸 + 按压缩放反馈。
public struct GlassSmallButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(AppleToken.footnoteFont)
            .foregroundStyle(AppleToken.actionBlue)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .glassEffect(.regular.interactive(), in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// 独立玻璃输入框：TextField / SecureField 放在玻璃圆角矩形里，带可选 leading 图标。
/// 适用：独立成行的输入框。已在玻璃卡片里的设置行不要再套它（不要玻璃套玻璃）；
/// 聊天主输入框是整条悬浮胶囊（+ / 输入 / 麦克风 / 发送一体），不在此列。
public struct GlassTextField: View {
    public let placeholder: String
    public let icon: String?
    public let isSecure: Bool
    public let axis: Axis
    @Binding public var text: String

    public init(placeholder: String, text: Binding<String>, icon: String? = nil, isSecure: Bool = false, axis: Axis = .horizontal) {
        self.placeholder = placeholder
        self._text = text
        self.icon = icon
        self.isSecure = isSecure
        self.axis = axis
    }

    public var body: some View {
        HStack(spacing: AppleToken.spacing8) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(AppleToken.actionBlue)
            }
            if isSecure {
                SecureField(placeholder, text: $text)
                    .font(AppleToken.bodyFont)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
            } else {
                TextField(placeholder, text: $text, axis: axis)
                    .font(AppleToken.bodyFont)
            }
        }
        .padding(.horizontal, AppleToken.spacing12)
        .padding(.vertical, 10)
        .liquidGlass(cornerRadius: AppleToken.radiusSelected)
    }
}

/// 玻璃加载提示：ProgressView + 文字，放在玻璃胶囊里。
/// 用于异步检测进行中（配对页“重新检测”时），不要用裸露的 ProgressView。
public struct GlassLoadingPill: View {
    public let text: String

    public init(text: String) {
        self.text = text
    }

    public var body: some View {
        HStack(spacing: 8) {
            ProgressView()
            Text(text)
                .font(AppleToken.footnoteFont)
                .foregroundStyle(AppleToken.secondaryText)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .liquidGlassCapsule()
    }
}

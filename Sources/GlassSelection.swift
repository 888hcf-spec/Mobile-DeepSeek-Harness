// 选择类组件：分段控件、开关行、勾选钮。
// 液态玻璃只按 Apple 官方文档《将 Liquid Glass 应用于自定义视图》：
// https://developer.apple.com/cn/documentation/swiftui/applying-liquid-glass-to-custom-views
// 要点：多个玻璃效果放进一个 GlassEffectContainer(spacing: 与布局间距相同)；
// 过渡用 glassEffectID(_:in:) + glassEffectTransition(.matchedGeometry)；
// tint 只用来突显；不要手绘渐变、描边、阴影、高光来冒充玻璃。
// 本文件已删掉之前自绘的假玻璃：GlassSlidingPill 里的渐变、白色描边、阴影、
// 顶部高光，GlassToggleRow 里的自绘开关，GlassCheckButton 里的描边圆圈。
// 注意：GlassCheckButton 只是通用勾选控件，不得用来冒充配对验证；
// 配对状态一律走 Sources/PokiPairing.swift 的真实探测。
// v0.1.6：圆角全部加大——分段控件选中块圆角 18、轨道圆角 24，不再用 11 / 14 的小圆角。
//
// 分段控件重叠修复说明：旧实现把 GlassEffectContainer 直接套在按钮外面、
// 里面没有 HStack，按钮在容器里竖着叠成一个高椭圆，文字互相重叠、变灰、
// Sunset orange 被截断。改成普通 HStack 横向等宽排布（不要竖排），轨道只用
// 一层圆角矩形，不再用 liquidGlassCapsule 大椭圆套小椭圆；选中项后面只有
// 一个圆角小方块，用 glassEffectID + glassEffectTransition(.matchedGeometry) 横向变形滑过去；文字墨色、两行也不截断。
import SwiftUI

/// 液态玻璃滑动药丸：选中态的玻璃底。
/// 只是 glassEffect 本身，不再叠加渐变、描边、阴影或高光。
/// 调用处如需移动过渡，在外层包 GlassEffectContainer，
/// 再给它加 .glassEffectID(_:in:) + .glassEffectTransition(.matchedGeometry)，
/// 不要用 matchedGeometryEffect。
public struct GlassSlidingPill: View {
    public let cornerRadius: CGFloat

    public init(cornerRadius: CGFloat = 999) {
        self.cornerRadius = cornerRadius
    }

    public var body: some View {
        Group {
            if cornerRadius >= 999 {
                Color.clear.glassEffect(.regular.interactive(), in: Capsule())
            } else {
                Color.clear.glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            }
        }
    }
}

/// 横向分段控件：选项横向一排等宽排布，选中项后面一个圆角小方块横向滑过去。
/// 轨道是单层圆角矩形（不是胶囊），选中块是单层圆角矩形，不套椭圆；
/// 文字墨色、对比度够，长标题（Sunset orange）可换两行显示，不截断、不重叠。
public struct GlassSegmentedControl<Value: Hashable>: View {
    @Binding public var selection: Value
    public let options: [Value]
    public let title: (Value) -> String
    public let icon: (Value) -> String?

    @Namespace private var namespace

    public init(selection: Binding<Value>, options: [Value], title: @escaping (Value) -> String, icon: @escaping (Value) -> String? = { _ in nil }) {
        self._selection = selection
        self.options = options
        self.title = title
        self.icon = icon
    }

    public var body: some View {
        GlassEffectContainer(spacing: 2) { HStack(spacing: 2) {
            ForEach(options, id: \.self) { option in
                Button {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                        selection = option
                    }
                } label: {
                    HStack(spacing: 4) {
                        if let iconName = icon(option) {
                            Image(systemName: iconName)
                                .font(.system(size: 11, weight: .semibold))
                        }
                        Text(title(option))
                            .font(AppleToken.footnoteFont)
                            .lineLimit(2)
                            .minimumScaleFactor(0.65)
                            .multilineTextAlignment(.center)
                    }
                    .foregroundStyle(selection == option ? AppleToken.ink : AppleToken.secondaryText)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 7)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background {
                        if selection == option {
                            RoundedRectangle(cornerRadius: AppleToken.radiusSelected, style: .continuous)
                                .fill(Color.clear).glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: AppleToken.radiusSelected, style: .continuous)).glassEffectID("glassSegment", in: namespace).glassEffectTransition(.matchedGeometry)
                                // 旧的 matchedGeometryEffect 已删：变形由 glassEffectID + glassEffectTransition 负责
                                // 旧的阴影已删：亮边由 glassEffect 自己画
                        }
                    }
                    .contentShape(RoundedRectangle(cornerRadius: AppleToken.radiusSelected, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        }.padding(3)
        .frame(maxWidth: .infinity)
        .background {
            RoundedRectangle(cornerRadius: AppleToken.radiusCard, style: .continuous)
                .fill(Color.clear).glassEffect(.regular, in: RoundedRectangle(cornerRadius: AppleToken.radiusCard, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: AppleToken.radiusCard, style: .continuous)
                        .stroke(AppleToken.hairline, lineWidth: 0.5)
                )
        }
    }
}

/// 带图标、副标题的开关行：图标、文字、开关各占一行位置，互不重叠。
public struct GlassToggleRow: View {
    public let title: String
    public let subtitle: String?
    public let icon: String?
    @Binding public var isOn: Bool

    public init(title: String, subtitle: String? = nil, icon: String? = nil, isOn: Binding<Bool>) {
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
        self._isOn = isOn
    }

    public var body: some View {
        HStack(spacing: AppleToken.spacing12) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(AppleToken.actionBlue)
                    .frame(width: 30, height: 30)
                    .liquidGlassCircle()
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(AppleToken.bodyFont)
                    .foregroundStyle(AppleToken.ink)
                if let subtitle {
                    Text(subtitle)
                        .font(AppleToken.footnoteFont)
                        .foregroundStyle(AppleToken.secondaryText)
                }
            }
            Spacer()
            Toggle("", isOn: $isOn)
                .labelsHidden()
                .accessibilityLabel(title)
        }
    }
}

/// 圆角勾选钮：勾选态用系统蓝色玻璃底 + 白色勾，不再自绘描边圆圈。
public struct GlassCheckButton: View {
    @Binding public var isDone: Bool

    public init(isDone: Binding<Bool>) {
        self._isDone = isDone
    }

    public var body: some View {
        Button {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                isDone.toggle()
            }
        } label: {
            ZStack {
                Color.clear
                    .frame(width: 28, height: 28)
                    .glassEffect(isDone ? .regular.tint(AppleToken.actionBlue) : .regular, in: Circle())
                if isDone {
                    Image(systemName: "checkmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Color.white)
                }
            }
        }
        .buttonStyle(.plain)
    }
}

// 选择类组件：分段控件、开关行、勾选钮。
// 做法只按 Apple 官方文档《将 Liquid Glass 应用于自定义视图》：
// https://developer.apple.com/cn/documentation/swiftui/applying-liquid-glass-to-custom-views
// 要点：多个玻璃效果放进一个 GlassEffectContainer(spacing: 与布局间距相同)；
// 过渡用 glassEffectID(_:in:) + glassEffectTransition(.matchedGeometry)；
// tint 只用来突显；不要手绘渐变、描边、阴影、高光来冒充玻璃。
// 本文件已删掉之前自绘的假玻璃：GlassSlidingPill 里的渐变、白色描边、阴影、
// 顶部高光，GlassToggleRow 里的自绘开关，GlassCheckButton 里的描边圆圈。
// 注意：GlassCheckButton 只是通用勾选控件，不得用来冒充配对验证；
// 配对状态一律走 Sources/PokiPairing.swift 的真实探测。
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

/// 液态玻璃分段控件：选中项的玻璃药丸在选项之间变形移动。
/// 按文档做法：一个 GlassEffectContainer(spacing: 与 HStack 间距相同)，
/// 选中药丸用 glassEffectID + glassEffectTransition(.matchedGeometry)，
/// 替代之前的 matchedGeometryEffect；外层轨道只用一层 liquidGlassCapsule，
/// 不再给药丸和轨道各叠一层假玻璃。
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
        HStack(spacing: 2) {
            GlassEffectContainer(spacing: 2) {
                ForEach(options, id: \.self) { option in
                    Button {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                            selection = option
                        }
                    } label: {
                        HStack(spacing: 4) {
                            if let iconName = icon(option) {
                                Image(systemName: iconName)
                            }
                            Text(title(option))
                        }
                        .font(AppleToken.footnoteFont)
                        .foregroundStyle(selection == option ? AppleToken.ink : AppleToken.secondaryText)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background {
                            if selection == option {
                                Color.clear
                                    .glassEffect(.regular, in: Capsule())
                                    .glassEffectID("glassSegment", in: namespace)
                                    .glassEffectTransition(.matchedGeometry)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(2)
        .liquidGlassCapsule()
    }
}

/// 带图标和副标题的开关行：开关用原生 Toggle，不再自绘开关轨道和圆柄。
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
                Text(title).font(AppleToken.bodyFont).foregroundStyle(AppleToken.ink)
                if let subtitle {
                    Text(subtitle).font(AppleToken.footnoteFont).foregroundStyle(AppleToken.secondaryText)
                }
            }
            Spacer()
            Toggle("", isOn: $isOn)
                .labelsHidden()
                .accessibilityLabel(title)
        }
    }
}

/// 液态玻璃勾选圆钮：通用勾选控件，状态用 glassEffect + tint 表达。
/// 选中时 tint 蓝色突显（文档做法），未选中时是普通玻璃圆圈。
/// 不得用它来冒充配对验证，配对状态见 PokiPairing。
public struct GlassCheckButton: View {
    @Binding public var isDone: Bool

    public init(isDone: Binding<Bool>) { self._isDone = isDone }

    public var body: some View {
        Button {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { isDone.toggle() }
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

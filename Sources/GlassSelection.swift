import SwiftUI

// MARK: - 全 App 通用液态玻璃滑块
// 凡是滑动切换、点选多选项的地方都用同一套做法：选中项后面有一块
// 带折射和边缘高光的液态玻璃小方块 / 胶囊，切换时小方块用 matchedGeometryEffect 滑过去。
// 用到：底部导航栏、侧边栏选项、设置页分段选择、开关选项、任务页筛选。

/// 滑动的液态玻璃小方块 / 胶囊本体：折射底色 + 边缘高光 + 顶部亮边。
public struct GlassSlidingPill: View {
    public var cornerRadius: CGFloat = 999
    public init(cornerRadius: CGFloat = 999) {
        self.cornerRadius = cornerRadius
    }
    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
    }
    public var body: some View {
        ZStack {
            shape.fill(Color.white.opacity(0.20))
            if #available(iOS 26.0, *) {
                shape.fill(.clear)
                    .glassEffect(.regular.tint(Color.white.opacity(0.22)).interactive(), in: shape)
            } else {
                shape.fill(.ultraThinMaterial)
            }
            // 边缘高光
            shape.stroke(Color.white.opacity(0.65), lineWidth: 0.8)
            // 折射：左上亮、右下暗的斜向高光
            LinearGradient(
                colors: [Color.white.opacity(0.5), Color.white.opacity(0.08), Color.clear],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            .clipShape(shape)
            // 顶部亮边
            VStack {
                Capsule().fill(Color.white.opacity(0.55)).frame(height: 1.2).padding(.horizontal, 8)
                Spacer()
            }
            .clipShape(shape)
        }
        .shadow(color: Color.black.opacity(0.14), radius: 6, x: 0, y: 2)
    }
}

/// 液态玻璃分段选择：语言 / 外观 / 小鲸鱼样式与颜色 / 任务筛选都用它。
public struct GlassSegmentedControl<Value: Hashable>: View {
    @Binding public var selection: Value
    public let options: [Value]
    public let title: (Value) -> String
    public let icon: (Value) -> String?
    @Namespace private var namespace

    public init(
        selection: Binding<Value>,
        options: [Value],
        title: @escaping (Value) -> String,
        icon: @escaping (Value) -> String? = { _ in nil }
    ) {
        self._selection = selection
        self.options = options
        self.title = title
        self.icon = icon
    }

    public var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.self) { option in
                let isSelected = selection == option
                Button {
                    withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) {
                        selection = option
                    }
                } label: {
                    HStack(spacing: 5) {
                        if let iconName = icon(option) {
                            Image(systemName: iconName)
                                .font(.system(size: 13, weight: .semibold))
                        }
                        Text(title(option))
                            .font(AppleToken.bodyFont)
                            .lineLimit(1)
                    }
                    .foregroundStyle(isSelected ? AppleToken.ink : AppleToken.secondaryText)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 9)
                    .frame(maxWidth: .infinity)
                    .background {
                        if isSelected {
                            GlassSlidingPill()
                                .matchedGeometryEffect(id: "glassSegment", in: namespace)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .liquidGlassCapsule()
    }
}

/// 液态玻璃开关行：开关本身是一条玻璃轨道，玻璃小圆块在里面左右滑动。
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
            Button {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { isOn.toggle() }
            } label: {
                ZStack(alignment: isOn ? .trailing : .leading) {
                    Capsule()
                        .fill(isOn ? AppleToken.actionBlue.opacity(0.4) : Color.gray.opacity(0.28))
                        .frame(width: 56, height: 32)
                    Circle()
                        .fill(Color.white.opacity(0.85))
                        .frame(width: 26, height: 26)
                        .overlay(Circle().stroke(Color.white.opacity(0.7), lineWidth: 0.8))
                        .shadow(color: Color.black.opacity(0.2), radius: 3, x: 0, y: 1)
                        .padding(3)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(title)
        }
    }
}

/// 液态玻璃勾选圆钮：配对指引每一步的「已完成 / 未完成」状态就用它点。
public struct GlassCheckButton: View {
    @Binding public var isDone: Bool
    public init(isDone: Binding<Bool>) { self._isDone = isDone }
    public var body: some View {
        Button {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { isDone.toggle() }
        } label: {
            ZStack {
                Circle().fill(isDone ? AppleToken.actionBlue : Color.gray.opacity(0.18))
                    .frame(width: 28, height: 28)
                if isDone {
                    Circle().stroke(Color.white.opacity(0.7), lineWidth: 0.8)
                    Image(systemName: "checkmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Color.white)
                } else {
                    Circle().stroke(Color.white.opacity(0.5), lineWidth: 0.8)
                }
            }
        }
        .buttonStyle(.plain)
    }
}

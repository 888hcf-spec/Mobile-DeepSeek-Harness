// GlassOptionPicker.swift — v0.1.7
//
// 把原来横向排布的分段控件换成“按钮 + 大液态玻璃选项卡”：
// 点按钮弹出大的液态玻璃长方形选项卡（GlassOptionSheet），选项带图标、当前选中带对勾。
// 参数与 GlassSegmentedControl 一致（selection / options / title / icon），只多一个 sheetTitle（弹出卡片的标题），
// 调用处改个名字、加一个标题即可，其余参数原样不动。
// 选中项的 id 用 String(describing:) 生成，同一枚举内唯一；选后把对应的枚举值写回 selection。
import SwiftUI

public struct GlassOptionPicker<Value: Hashable>: View {
    public let sheetTitle: String
    @Binding public var selection: Value
    public let options: [Value]
    public let title: (Value) -> String
    public let icon: (Value) -> String?
    @State private var showSheet = false

    public init(sheetTitle: String, selection: Binding<Value>, options: [Value], title: @escaping (Value) -> String, icon: @escaping (Value) -> String? = { _ in nil }) {
        self.sheetTitle = sheetTitle
        self._selection = selection
        self.options = options
        self.title = title
        self.icon = icon
    }

    private var glassOptions: [GlassOption] {
        options.map { GlassOption(id: String(describing: $0), title: title($0), icon: icon($0)) }
    }

    public var body: some View {
        Button(action: { showSheet = true }) {
            HStack(spacing: 8) {
                if let currentIcon = icon(selection) {
                    Image(systemName: currentIcon)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(AppleToken.actionBlue)
                }
                Text(title(selection))
                    .font(AppleToken.bodyFont)
                    .foregroundStyle(AppleToken.ink)
                Spacer()
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(AppleToken.secondaryText)
            }
            .padding(.horizontal, AppleToken.spacing12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.plain)
        .liquidGlassCapsule()
        .sheet(isPresented: $showSheet) {
            GlassOptionSheet(
                title: sheetTitle,
                options: glassOptions,
                selectedID: String(describing: selection),
                onSelect: { id in
                    if let found = options.first(where: { String(describing: $0) == id }) {
                        selection = found
                    }
                }
            )
            .presentationDetents([.medium])
            .presentationBackground(.clear)
        }
    }
}

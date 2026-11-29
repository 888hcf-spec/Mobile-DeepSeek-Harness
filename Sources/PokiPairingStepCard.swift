// PokiPairingStepCard.swift — v0.1.7
//
// 配对步骤卡片：每步一个卡片（标题 + 一句话说明 + 展开看详情）。
// 卡片头常显：状态图标 + 标题（未完成的加粗高亮）+ 状态彩色胶囊；点卡片头展开/收起详情。
// 详情：说明文字行高约 1.6（.lineSpacing(8)）、命令行用等宽字体单独成块；另显示备注、上次检测时间与手动确认按钮。
// 状态颜色：已验证绿、待验证灰、失败红、手动确认琥珀；卡片按优先级排序（被阻断 → 未验证 → 手动确认 → 已验证），必须先做的放前面。

import SwiftUI

extension PairingCheckStatus {
    /// 排序优先级：数字越小越靠前（必须先做的放前面）。
    var priority: Int {
        switch self {
        case .blocked: return 0
        case .unverified: return 1
        case .manual: return 2
        case .verified: return 3
        }
    }

    var iconName: String {
        switch self {
        case .verified: return "checkmark.circle.fill"
        case .manual: return "exclamationmark.circle.fill"
        case .unverified: return "circle"
        case .blocked: return "xmark.circle.fill"
        }
    }

    var color: Color {
        switch self {
        case .verified: return .green
        case .manual: return .orange
        case .unverified: return AppleToken.secondaryText
        case .blocked: return .red
        }
    }
}

/// 按优先级排序并按位置过滤：被阻断（要处理）→ 未验证（要做）→ 手动确认 → 已验证（已完成）。
public func sortedPairingSteps(_ steps: [PokiPairingStep], location: PairingLocation) -> [PokiPairingStep] {
    steps.filter { $0.location == location }.sorted { $0.status.priority < $1.status.priority }
}

public struct PokiPairingStepCard: View {
    public let step: PokiPairingStep
    public let ddiSteps: [String]
    public let model: PokiPairingModel?
    @State private var isExpanded: Bool

    public init(step: PokiPairingStep, ddiSteps: [String] = [], model: PokiPairingModel? = nil) {
        self.step = step
        self.ddiSteps = ddiSteps
        self.model = model
        self._isExpanded = State(initialValue: step.status != .verified)
    }

    private var needsAction: Bool { step.status != .verified }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button(action: { withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { isExpanded.toggle() } }) {
                HStack(spacing: 8) {
                    Image(systemName: step.status.iconName)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(step.status.color)
                    Text(step.title)
                        .font(AppleToken.headlineFont)
                        .fontWeight(needsAction ? .bold : .semibold)
                        .foregroundStyle(AppleToken.ink)
                    Spacer()
                    Text(step.status.label)
                        .font(AppleToken.footnoteFont)
                        .fontWeight(.semibold)
                        .foregroundStyle(step.status.color)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(step.status.color.opacity(0.15))
                        .clipShape(Capsule())
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(AppleToken.secondaryText)
                }
            }
            .buttonStyle(.plain)
            Text(step.whereToDo)
                .font(AppleToken.footnoteFont)
                .foregroundStyle(AppleToken.actionBlue)
            if isExpanded {
                Text(step.detail)
                    .font(AppleToken.footnoteFont)
                    .foregroundStyle(AppleToken.secondaryText)
                    .lineSpacing(8)
                if step.id == "ddi" && !ddiSteps.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(ddiSteps, id: \.self) { guideStep in
                            Text(guideStep)
                                .font(.system(.footnote, design: .monospaced))
                                .foregroundStyle(AppleToken.ink)
                        }
                    }
                    .padding(AppleToken.spacing12)
                    .background(Color.primary.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: AppleToken.radiusMD, style: .continuous))
                }
                if let note = step.note {
                    Text(note)
                        .font(AppleToken.footnoteFont)
                        .foregroundStyle(AppleToken.secondaryText)
                }
                if let checked = step.lastCheckedAt {
                    Text("上次检测：\(checked, format: .dateTime.month().day().hour().minute())")
                        .font(AppleToken.captionFont)
                        .foregroundStyle(AppleToken.secondaryText)
                }
                if step.isManualOnly, let model {
                    if step.status == .manual {
                        if let confirmed = step.manualConfirmedAt {
                            Text("手动确认于 \(confirmed, format: .dateTime.month().day().hour().minute())，未由系统验证")
                                .font(AppleToken.captionFont)
                                .foregroundStyle(AppleToken.secondaryText)
                        }
                        Button("取消手动确认") {
                            model.clearManualConfirmation(stepID: step.id)
                        }
                        .font(AppleToken.footnoteFont)
                    } else {
                        Button("我已按上面去做，手动确认") {
                            model.confirmManually(stepID: step.id)
                        }
                        .font(AppleToken.footnoteFont)
                    }
                }
            }
        }
        .padding(AppleToken.spacing12)
        .liquidGlass(cornerRadius: AppleToken.radiusCard)
    }
}

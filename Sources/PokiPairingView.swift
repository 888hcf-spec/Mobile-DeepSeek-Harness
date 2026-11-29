// 设置页配对界面：用 PokiPairingModel 渲染，每步显示真实状态。
// 分开写“电脑上做”和“手机设置里做”；做不到真检测的步骤标明
// “手动确认·未由系统验证”，绝不打勾冒充；本 IPA 仍做不到的环节单独列出。
// v0.1.6：DDI 一步下面展开按本机 iOS 版本生成的下载与挂载步骤
// （DeveloperDiskImageGuide.ddiDownloadSteps）；“重新检测”改成液态玻璃胶囊按钮。
import SwiftUI

public struct PokiPairingView: View {
    @StateObject private var model = PokiPairingModel()

    public init() {}

    public var body: some View {
        VStack(alignment: .leading, spacing: AppleToken.spacing17) {
            header
            section(title: "电脑上做", location: .computer)
            section(title: "手机设置里做", location: .phoneSettings)
            section(title: "在本 App 里做", location: .inApp)
            limitationsSection
        }
        .task {
            await model.refresh()
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Poki 配对：真机操控")
                .font(AppleToken.titleFont)
                .foregroundStyle(AppleToken.ink)
            Text(model.controlReady ? "控制通道已通：Agent 可以读屏、点按、输入。" : "控制通道未通：先按下面步骤配对，全部通过后 Agent 才能操控手机。")
                .font(AppleToken.bodyFont)
                .foregroundStyle(AppleToken.secondaryText)
            Text("控制通道只连本机回环 127.0.0.1:8100，不连任何外部服务器；密钥只存本机。")
                .font(AppleToken.footnoteFont)
                .foregroundStyle(AppleToken.secondaryText)
            HStack(spacing: 12) {
                Button {
                    Task { await model.refresh() }
                } label: {
                    Label("重新检测", systemImage: "arrow.clockwise")
                }
                .buttonStyle(AppleSecondaryButtonStyle())
                .disabled(model.isRefreshing)
                if let last = model.lastRefreshAt {
                    Text("上次检测：\(last, format: .dateTime.month().day().hour().minute())")
                        .font(AppleToken.footnoteFont)
                        .foregroundStyle(AppleToken.secondaryText)
                }
            }
        }
    }

    @ViewBuilder
    private func section(title: String, location: PairingLocation) -> some View {
        let items = sortedPairingSteps(model.steps, location: location)
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text(title)
                    .font(AppleToken.headlineFont)
                    .foregroundStyle(AppleToken.ink)
                ForEach(items) { step in
                    PokiPairingStepCard(step: step, ddiSteps: model.ddiDownloadSteps)
                }
            }
        }
    }

    @ViewBuilder
    private func stepRow(_ step: PokiPairingStep) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                statusIcon(step.status)
                Text(step.title)
                    .font(AppleToken.headlineFont)
                    .foregroundStyle(AppleToken.ink)
                Spacer()
                Text(step.status.label)
                    .font(AppleToken.footnoteFont)
                    .foregroundStyle(statusColor(step.status))
            }
            Text(step.detail)
                .font(AppleToken.footnoteFont)
                .foregroundStyle(AppleToken.secondaryText)
            Text(step.whereToDo)
                .font(AppleToken.footnoteFont)
                .foregroundStyle(AppleToken.actionBlue)
            if step.id == "ddi" {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(model.ddiDownloadSteps, id: \.self) { guideStep in
                        HStack(alignment: .top, spacing: 6) {
                            Text("·")
                            Text(guideStep)
                        }
                        .font(AppleToken.footnoteFont)
                        .foregroundStyle(AppleToken.secondaryText)
                    }
                }
                .padding(.top, 4)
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
            if step.isManualOnly {
                if step.status == .manual {
                    manualNote(step)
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
        .padding(AppleToken.spacing12)
        .liquidGlassCard()
    }

    @ViewBuilder
    private func manualNote(_ step: PokiPairingStep) -> some View {
        if let confirmed = step.manualConfirmedAt {
            Text("手动确认于 \(confirmed, format: .dateTime.month().day().hour().minute())，未由系统验证")
                .font(AppleToken.captionFont)
                .foregroundStyle(AppleToken.secondaryText)
        }
    }

    private var limitationsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("本 IPA 仍做不到的环节")
                .font(AppleToken.headlineFont)
                .foregroundStyle(AppleToken.ink)
            ForEach(limitations, id: \.self) { item in
                HStack(alignment: .top, spacing: 6) {
                    Text("·")
                    Text(item)
                }
                .font(AppleToken.footnoteFont)
                .foregroundStyle(AppleToken.secondaryText)
            }
        }
        .padding(AppleToken.spacing12)
        .liquidGlassCard()
    }

    private var limitations: [String] {
        [
            "不能从本机安装或启动 Runner：本 IPA 没有 packet tunnel（需要 Network Extension 权利），也没有 Mac / Windows 安装器；Runner 必须在电脑上装好并启动。",
            "不能代开开发者模式与 UI Automation，也不能自动挂载 DDI：这些步骤只能在手机设置与电脑上人手做。",
            "不能代点系统弹窗：首次连电脑点“信任此电脑”、首次开 Automation 输 iPhone 密码，都要人手点。",
            "免费 Apple ID 签名 7 天到期后 Runner 失效，需在电脑上重新签名安装。",
            "手机重启或 Runner 退出后，控制通道即断开，需重新在电脑上启动 Runner。",
            "模型一次只给一个动作；付款、删除、发消息等敏感操作执行前会先停下来问你。"
        ]
    }

    private func statusIcon(_ status: PairingCheckStatus) -> some View {
        switch status {
        case .verified:
            return AnyView(Image(systemName: "checkmark.circle.fill").foregroundStyle(.green))
        case .manual:
            return AnyView(Image(systemName: "exclamationmark.circle.fill").foregroundStyle(.orange))
        case .unverified:
            return AnyView(Image(systemName: "circle").foregroundStyle(.gray))
        case .blocked:
            return AnyView(Image(systemName: "xmark.circle.fill").foregroundStyle(.red))
        }
    }

    private func statusColor(_ status: PairingCheckStatus) -> Color {
        switch status {
        case .verified: return .green
        case .manual: return .orange
        case .unverified: return AppleToken.secondaryText
        case .blocked: return .red
        }
    }
}

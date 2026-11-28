import SwiftUI

// MARK: - 像素风小鲸鱼：用像素块画鲸鱼，按 Agent 状态切换动作
// 空闲：轻轻上下浮动、眨眼；思考：左右张望；说话：嘴巴一张一合；
// 执行任务：上下跳动、喷水；做完：开心地蹦一下；已暂停：闭眼慢浮。

public enum PixelWhaleState {
    case idle
    case thinking
    case speaking
    case executing
    case done
    case paused
}

public struct PixelWhaleView: View {
    public let state: PixelWhaleState
    public let style: WhaleStyle
    public let color: Color
    @State private var tick = 0
    @State private var timer = Timer.publish(every: 0.18, on: .main, in: .common).autoconnect()

    private let pixelSize: CGFloat = 6

    public init(state: PixelWhaleState = .idle, style: WhaleStyle = .classic, color: Color = AppleToken.actionBlue) {
        self.state = state
        self.style = style
        self.color = color
    }

    // 20 列 x 11 行像素图：B = 身体，W = 白肚皮，. = 透明。头朝右，尾巴在左。
    private let rows: [String] = [
        "......BBBBBBBB......",
        "....BBBBBBBBBBBB....",
        "...BBBBBBBBBBBBBB...",
        "..BBBBBBBBBBBBBBBB..",
        ".BBBBBBBBBBBBBBBBBB.",
        "BBBBBBBBBBBBBBBBBBBB",
        "BBBBBBBBBBBBBBBBBBBB",
        ".BBBBWWWWWWBBBBBBB..",
        "..BBBWWWWWWBBBBBB...",
        "...BBBBBBBBBBBBB....",
        "....BBBBBBBBBB......"
    ]

    private var bodyColor: Color { color }
    private var mouthDark: Color { Color(red: 0.08, green: 0.12, blue: 0.2) }

    private var isBlinking: Bool {
        // 大约每 3 秒眨一次眼（空闲 / 暂停时明显）
        (state == .idle || state == .paused) && tick % 18 >= 16
    }

    private var eyeX: Int {
        // 思考：眼睛左右张望；其他状态看向右边
        if state == .thinking { return tick % 4 < 2 ? 13 : 17 }
        return 15
    }

    private var mouthOpen: Bool {
        state == .speaking && tick % 2 == 0
    }

    private var yOffset: CGFloat {
        switch state {
        case .idle: return CGFloat(sin(Double(tick) * 0.45)) * 3
        case .thinking: return CGFloat(sin(Double(tick) * 0.3)) * 1.5
        case .speaking: return CGFloat(sin(Double(tick) * 0.6)) * 1.5
        case .executing: return -abs(CGFloat(sin(Double(tick) * 0.9))) * 12
        case .done: return -abs(CGFloat(sin(Double(tick) * 1.1))) * 16
        case .paused: return 1
        }
    }

    private var rotation: Double {
        switch state {
        case .thinking: return sin(Double(tick) * 0.6) * 6
        case .executing: return -4
        default: return 0
        }
    }

    private func colorFor(x: Int, y: Int, char: Character) -> Color? {
        // 眼睛（会眨眼、会左右张望）
        if y == 4 && x == eyeX {
            if state == .paused { return bodyColor }
            return isBlinking ? bodyColor : Color(red: 0.1, green: 0.1, blue: 0.15)
        }
        if y == 4 && x == 15 && eyeX != 15 { return bodyColor }
        // 嘴巴：说话时一张一合，平时是一条小笑线
        if y == 7 && (15...17).contains(x) {
            if state == .speaking {
                return mouthOpen ? mouthDark : (x == 15 ? bodyColor : mouthDark)
            }
            return mouthDark
        }
        if y == 8 && (15...16).contains(x) && state == .speaking && mouthOpen {
            return mouthDark
        }
        // 腮红
        if y == 6 && x == 18 { return Color(red: 0.98, green: 0.6, blue: 0.65) }
        switch char {
        case "B": return bodyColor
        case "W": return Color.white
        default: return nil
        }
    }

    public var body: some View {
        VStack(spacing: 0) {
            // 执行任务时喷水：头顶三股像素水柱，忽高忽低
            if state == .executing {
                HStack(alignment: .bottom, spacing: pixelSize) {
                    ForEach(0..<3, id: \.self) { i in
                        Rectangle()
                            .fill(Color(red: 0.55, green: 0.85, blue: 1.0))
                            .frame(width: pixelSize, height: pixelSize * CGFloat([2, 4, 2][i] + (tick % 2 == 0 ? 1 : 0)))
                    }
                }
                .padding(.bottom, 2)
            }
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.offset) { rowIndex, row in
                    HStack(spacing: 0) {
                        ForEach(Array(row.enumerated()), id: \.offset) { colIndex, char in
                            if let pixelColor = colorFor(x: colIndex, y: rowIndex, char: char) {
                                Rectangle().fill(pixelColor).frame(width: pixelSize, height: pixelSize)
                            } else {
                                Rectangle().fill(Color.clear).frame(width: pixelSize, height: pixelSize)
                            }
                        }
                    }
                }
            }
            // 气泡样式：套一个液态玻璃泡泡
            .overlay {
                if style == .bubble {
                    Circle()
                        .stroke(Color.white.opacity(0.65), lineWidth: 1.5)
                        .frame(width: 132, height: 132)
                    Circle()
                        .fill(Color.white.opacity(0.5))
                        .frame(width: 10, height: 10)
                        .offset(x: 52, y: -52)
                }
            }
        }
        .scaleEffect(x: style == .round ? 1.14 : 1.0, y: style == .round ? 0.92 : 1.0)
        .rotationEffect(.degrees(rotation))
        .offset(y: yOffset)
        .animation(.easeInOut(duration: 0.18), value: tick)
        .onReceive(timer) { _ in tick += 1 }
    }
}

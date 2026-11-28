# DSH

DSH 是 iPhone 上的 AI 手机助手：说一句话，它就自己看屏幕、点按、输入，一步步帮你把任务做完。App 名 DSH，图标为 v5 版。

## 能做什么

- 💬 聊天即操作：在聊天页说出任务，Agent 自动看屏幕、规划并执行点按、输入、滑动等动作
- ⏸️ 实时状态栏：执行时顶端悬浮液态玻璃状态栏，显示当前步骤和动作，随时暂停 / 继续
- 🔑 密钥只存本机：API Key 只存在手机本地，不进仓库、不上报
- 🪟 iOS 26 液态玻璃：全 App Liquid Glass 风格，低版本自动回退毛玻璃

## 快速开始

1. 从 Actions Artifacts 下载未签名 IPA，自行签名安装。
2. 打开 App，在设置里选模型厂商并填入 API Key。
3. 在聊天页说出任务，例如“打开备忘录记一条”，看着顶端状态栏等它做完。

想自己编译：Mac + Xcode，`xcodegen generate` 后打开工程即可，详情见 [DESIGN.md](DESIGN.md)。

## 支持的模型厂商

OpenAI、Anthropic Claude、Google Gemini、xAI Grok、OpenRouter、DeepSeek、通义千问、Kimi、智谱 GLM、豆包、腾讯混元、百度文心一言、MiniMax、阶跃星辰。

## 技术栈

原生 SwiftUI + Swift 6，零第三方依赖；架构与设计见 [DESIGN.md](DESIGN.md)。

## 限制

- iOS 沙盒限制：普通 App 不能直接操控别的 App；第一版是 App 内 Agent + API 客户端，不是全自动操控整台手机的成品，跨 App 真机操控需另行验证，见 [DESIGN.md](DESIGN.md)。
- 需要自带模型 API Key，调用费用由模型厂商收取。

## 许可

MIT License。

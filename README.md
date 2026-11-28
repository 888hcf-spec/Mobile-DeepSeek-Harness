# Mobile DeepSeek Harness

Mobile DeepSeek Harness（简称 DSH）是 iPhone 上的 AI 手机助手：说一句话，它就自己看屏幕、点按、输入，一步步帮你把任务做完。App 名 Mobile DeepSeek Harness，图标为 v5 版。

## 能做什么

- 💬 聊天即操作：在聊天页说出任务，Agent 自动看屏幕、规划并执行点按、输入、滑动等动作
- ⏸️ 实时状态栏：执行时顶端悬浮液态玻璃状态栏，显示当前步骤和动作，随时暂停 / 继续
- 🔑 密钥只存本机：API Key 只存在手机本地，不进仓库、不上报
- 🪟 iOS 26 液态玻璃：全 App Liquid Glass 风格，要求 iOS 26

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

- 跨 App 操控：Agent 通过 WebDriverAgent 本机回环通道（127.0.0.1:8100）读屏、点按、输入；需先在电脑上安装 Runner、在手机设置里开开发者模式与 UI Automation，设置页每步会真实检测状态；本 IPA 不能自启 Runner、不能代开系统设置，免费签名 7 天到期，详见 [docs/PAIRING.md](docs/PAIRING.md) 与 [DESIGN.md](DESIGN.md)。
- 需要自带模型 API Key，调用费用由模型厂商收取。

## 许可

MIT License。

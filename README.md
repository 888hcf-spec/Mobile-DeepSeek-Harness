# DSH-iOS

## App 名和图标
App 名 DSH，显示名 DSH。图标在 DeepSeek 原图标鲸鱼造型的基础上微调（姿态微倾、身形收窄），做成液态玻璃风格化版本——半透明玻璃质感、蓝色渐变折射、边缘高光，深蓝底色，像苹果原生图标一样干净克制，没有重渲染和气泡，浅色深色模式都能看清。文件在 App/Assets.xcassets/AppIcon.appiconset/AppIcon.png。
DeepSeek 图标是 DeepSeek 的商标，本项目仅作 DSH App 图标参考使用。

DSH 苹果手机版：DeepSeek Harness 的 iPhone Agent。

参考项目：
- Poki — JosssphZhou/poki：开源 iPhone Agent，在真机上读屏、点按、输入，用自己的模型账号操作真实 App。本项目参考它的产品思路和 Agent 循环，不复制它的代码。
- dsh-Go — ccch1mneyyy/dsh-Go：DeepSeek Harness 的安卓手机版，本地跑 DSH 引擎或连远程 DSH，支持读屏、点按、输入。本项目是它在 iOS 上的对应尝试，iOS 版目前没有现成官方版本。
- DeepSeek Harness（DSH）：DeepSeek 的开源 Agent 框架，CLI 叫 dsh。本项目不内置 DSH 引擎，手机端通过 OpenAI 兼容 API 接模型。

## 能做什么
- 在 App 内和模型聊天，下任务。
- 接 OpenAI 兼容 API：DeepSeek、OpenAI、Gemini、OpenRouter，以及其他 OpenAI 兼容服务。API Key 只存在手机本地，不进仓库。
- Agent 循环：看屏幕 → 想下一步 → 执行动作 → 再看屏幕确认，循环直到任务完成或停下来问你。
- 动作模型：点按、输入、滑动、滚动、等待、截图、提问。
- 敏感操作先停下来等你确认：付款、删除、钱包、密码、验证码，一律不自动做。

## 不能做什么（先讲清楚）
- 普通 App 不能直接操控别的 App，这是 iOS 沙盒限制。
- 本仓库第一版是 App 内 Agent + 模拟操控界面 + API 客户端，不是已经能全自动操控整台手机的成品。
- 真机跨 App 操控要走 Poki 那条路：Mac 或 Windows 电脑 USB 安装一次、开开发者模式和自动化模式、按 Poki 的安装说明走，本仓库不提供绕过沙盒、越狱、漏洞利用的方法。
- 本仓库不提供已签名的 WeChat、Douyin 等第三方 App 改包，不提供破解、注入。

## 用法
1. 在 GitHub Actions 里下载 IPA（见下），用全能签自己签名安装。
2. 打开 App，在设置里填 Base URL、API Key、模型名，例如 DeepSeek：https://api.deepseek.com/v1，模型 deepseek-chat。
3. 在聊天里说任务，例如“打开备忘录记一条”，Agent 会一步步做，遇到要确认的会停下来问你。

## IPA 怎么来
每次推到 main 分支，GitHub Actions 会在 macOS 上用 Xcode 编译，产物 IPA 放在 Actions → Artifacts 里下载。IPA 是未签名的，装之前用全能签签一下。

## 项目结构
- README.md — 本文件
- DESIGN.md — 设计文档
- Sources/ — API 客户端、Agent 循环、动作模型、设置存储
- App/ — SwiftUI 界面：聊天、任务、设置
- project.yml — XcodeGen 项目定义，Actions 用它生成 Xcode 工程再编译
- .github/workflows/build-ipa.yml — 编译出 IPA 的工作流

## 许可
本仓库原创代码 MIT License。参考项目 Poki、dsh-Go 各自保留原许可。

## 技术栈

- 原生 SwiftUI + iOS 26 glassEffect（低版本 ultraThinMaterial 回退）为核心。
- 开源项目 Poki、dsh-Go、DeepSeek Harness 只作思路参考和补充，不直接依赖它们的 UI。
- UI Kit 自己封装在 Sources/LiquidGlass.swift。

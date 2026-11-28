import Foundation

/// 大厂 API 预设：只收国内外大厂，小厂商不收。
/// 模型名会变，设置里可以自己改。Key 只存在手机本地。
public enum APIFormat {
    case openAICompatible
    case anthropic
}

public struct ProviderPreset: Identifiable, Hashable {
    public let id: String
    public let name: String
    public let region: String
    public let baseURL: String
    public let defaultModel: String
    public let format: APIFormat
    public let keyHint: String
    public init(id: String, name: String, region: String, baseURL: String, defaultModel: String, format: APIFormat = .openAICompatible, keyHint: String) {
        self.id = id; self.name = name; self.region = region; self.baseURL = baseURL; self.defaultModel = defaultModel; self.format = format; self.keyHint = keyHint
    }
}

public let allProviders: [ProviderPreset] = [
    // 国外大厂
    ProviderPreset(id: "openai", name: "OpenAI", region: "国外", baseURL: "https://api.openai.com/v1", defaultModel: "gpt-5", keyHint: "OpenAI API Key（sk- 开头）"),
    ProviderPreset(id: "anthropic", name: "Anthropic Claude", region: "国外", baseURL: "https://api.anthropic.com/v1", defaultModel: "claude-sonnet-4-5", format: .anthropic, keyHint: "Anthropic API Key（sk-ant- 开头）"),
    ProviderPreset(id: "gemini", name: "Google Gemini", region: "国外", baseURL: "https://generativelanguage.googleapis.com/v1beta/openai", defaultModel: "gemini-2.5-pro", keyHint: "Google AI Studio API Key"),
    ProviderPreset(id: "grok", name: "xAI Grok", region: "国外", baseURL: "https://api.x.ai/v1", defaultModel: "grok-4", keyHint: "xAI API Key"),
    ProviderPreset(id: "openrouter", name: "OpenRouter", region: "国外", baseURL: "https://openrouter.ai/api/v1", defaultModel: "openrouter/auto", keyHint: "OpenRouter API Key"),
    // 国内大厂
    ProviderPreset(id: "deepseek", name: "DeepSeek", region: "国内", baseURL: "https://api.deepseek.com/v1", defaultModel: "deepseek-chat", keyHint: "DeepSeek API Key"),
    ProviderPreset(id: "qwen", name: "通义千问 Qwen", region: "国内", baseURL: "https://dashscope.aliyuncs.com/compatible-mode/v1", defaultModel: "qwen-plus", keyHint: "阿里云百炼 API Key"),
    ProviderPreset(id: "kimi", name: "Kimi / Moonshot", region: "国内", baseURL: "https://api.moonshot.ai/v1", defaultModel: "kimi-k2", keyHint: "Moonshot API Key"),
    ProviderPreset(id: "glm", name: "智谱 GLM", region: "国内", baseURL: "https://open.bigmodel.cn/api/paas/v4", defaultModel: "glm-4.6", keyHint: "智谱 API Key"),
    ProviderPreset(id: "doubao", name: "豆包 Doubao", region: "国内", baseURL: "https://ark.cn-beijing.volces.com/api/v3", defaultModel: "doubao-seed-1-6", keyHint: "火山引擎 API Key，模型名填你的 Endpoint ID 也可以"),
    ProviderPreset(id: "hunyuan", name: "腾讯混元", region: "国内", baseURL: "https://api.hunyuan.cloud.tencent.com/v1", defaultModel: "hunyuan-turbos-latest", keyHint: "腾讯云 API Key"),
    ProviderPreset(id: "qianfan", name: "百度文心 / 千帆", region: "国内", baseURL: "https://qianfan.baidubce.com/v2", defaultModel: "ernie-4.5-turbo", keyHint: "百度千帆 API Key"),
    ProviderPreset(id: "minimax", name: "MiniMax", region: "国内", baseURL: "https://api.minimax.io/v1", defaultModel: "MiniMax-M2.1", keyHint: "MiniMax API Key"),
    ProviderPreset(id: "stepfun", name: "阶跃星辰 StepFun", region: "国内", baseURL: "https://api.stepfun.com/v1", defaultModel: "step-3", keyHint: "StepFun API Key")
]

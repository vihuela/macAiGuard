import Foundation
import SwiftUI

enum CheckStatus: String, Sendable {
    case pass
    case fail
    case warn
    case checking

    var label: String {
        switch self {
        case .pass: return "通过"
        case .fail: return "未配置"
        case .warn: return "需注意"
        case .checking: return "检测中"
        }
    }

    var icon: String {
        switch self {
        case .pass: return "checkmark.shield.fill"
        case .fail: return "xmark.octagon.fill"
        case .warn: return "exclamationmark.triangle.fill"
        case .checking: return "arrow.triangle.2.circlepath"
        }
    }

    var color: Color {
        switch self {
        case .pass: return Color(red: 0.20, green: 0.83, blue: 0.60)
        case .fail: return Color(red: 0.97, green: 0.44, blue: 0.44)
        case .warn: return Color(red: 0.98, green: 0.75, blue: 0.14)
        case .checking: return Color(red: 0.22, green: 0.74, blue: 0.97)
        }
    }
}

enum CheckCategory: String, CaseIterable, Identifiable, Sendable {
    case clashBoost = "一、Clash 满血加强"
    case commonAI   = "二、GPT / Gemini / Claude 公共 AI 配置"
    case claudeOnly = "三、Claude 专属防封保护"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .clashBoost: return "bolt.fill"
        case .commonAI:   return "shield.lefthalf.filled"
        case .claudeOnly: return "lock.shield.fill"
        }
    }
}

enum FixAction: String, Sendable {
    case applyClashConfig
    case reloadClash
    case syncMetaCubeX
    case disableWifiIPv6
    case applyClaudeGuard
    case cleanOldKeychain
    case cleanDesktopCache
    case openClashVerge

    var buttonTitle: String {
        switch self {
        case .applyClashConfig: return "写入 Clash 配置"
        case .reloadClash: return "重载 Clash"
        case .syncMetaCubeX: return "同步最新规则"
        case .disableWifiIPv6: return "一键关 IPv6"
        case .applyClaudeGuard: return "部署硬熔断"
        case .cleanOldKeychain: return "清理旧钥匙串"
        case .cleanDesktopCache: return "清理旧缓存"
        case .openClashVerge: return "打开 Clash"
        }
    }
}

struct CheckItem: Identifiable, Sendable {
    let id: String
    let category: CheckCategory
    let title: String
    var status: CheckStatus
    var detail: String
    var guidance: String
    var fixAction: FixAction?
}

struct ISPConfig: Sendable, Equatable {
    var server: String = ""
    var port: String = "12324"
    var username: String = ""
    var password: String = ""
    var countryCode: String = "US"
    var clashPort: String = "7897"
    var timezone: String = "America/Los_Angeles"
    var realClaudePath: String = "/opt/homebrew/bin/claude"
    var activeNetworkService: String = "Wi-Fi"

    var isISPComplete: Bool {
        !server.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !port.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !password.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// True if user started typing static IP fields partially (so we warn instead of silently ignoring)
    var hasPartialISPInput: Bool {
        let s = !server.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let u = !username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let p = !password.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return (s || u || p) && !isISPComplete
    }
}

struct VPNNodeSnapshot: Sendable {
    let nodeName: String        // e.g. "🇨🇳 TWN 台湾 01"
    let nodeType: String        // e.g. "Trojan" / "Shadowsocks" / "Vless"
    let aiGroupNode: String     // Active node in 🤖 AI group if present
    let report: IPPurityReport
}

struct IPPurityReport: Sendable, Codable {
    let ip: String
    let country: String
    let countryCode: String
    let regionName: String
    let city: String
    let zip: String
    let timezone: String
    let asn: String
    let cidrRange: String
    let isp: String
    let org: String
    let rdns: String
    let hosting: Bool
    let ipApiProxy: Bool
    let proxyCheckProxy: Bool
    let proxyCheckType: String
    let proxyCheckRisk: Int?       // 0-100 (lower is better)
    let scamalyticsScore: Int?     // 0-100 (lower is better)
    let scamalyticsRisk: String?   // low / medium / high
    let ipApiLocation: String
    let proxyCheckLocation: String
    let devicesOnIP: Int?
    let devicesOnSubnet: Int?

    /// Synthesized 0-100 purity score (100 = cleanest residential IP)
    var purityScore: Int {
        var score = 100
        if let sc = scamalyticsScore { score -= min(sc, 60) }
        if let pc = proxyCheckRisk { score -= min(pc / 2, 40) }
        if hosting { score -= 25 }
        if ipApiProxy || proxyCheckProxy { score -= 30 }
        return max(0, min(100, score))
    }

    var grade: String {
        switch purityScore {
        case 95...100: return "S"
        case 85..<95: return "A"
        case 70..<85: return "B"
        case 50..<70: return "C"
        default: return "D"
        }
    }

    var gradeLabel: String {
        switch grade {
        case "S": return "极纯净 · 原生独享级"
        case "A": return "纯净 · 适合主力 AI"
        case "B": return "良好 · 轻度风控风险"
        case "C": return "一般 · 存在机房/代理特征"
        default: return "高危 · 建议更换住宅 IP"
        }
    }

    var gradeColor: Color {
        switch grade {
        case "S": return Color(red: 0.20, green: 0.83, blue: 0.60)
        case "A": return Color(red: 0.22, green: 0.74, blue: 0.97)
        case "B": return Color(red: 0.98, green: 0.75, blue: 0.14)
        default: return Color(red: 0.97, green: 0.44, blue: 0.44)
        }
    }

    var isCleanResidential: Bool {
        !hosting && !ipApiProxy && !proxyCheckProxy && (scamalyticsScore ?? 0) <= 15 && (proxyCheckRisk ?? 0) <= 15
    }

    var summaryLine: String {
        "\(city), \(regionName), \(countryCode) · \(isp) · 时区 \(timezone)"
    }
}

struct RuleSetEntry: Identifiable, Sendable {
    let id: String          // "ai_openai.mrs"
    let label: String       // "OpenAI" / "Anthropic" / "Gemini"
    let localBytes: Int
    let updatedAt: String   // e.g. "12-17 10:14"
    let state: RuleSyncState
}

enum RuleSyncState: Sendable, Equatable {
    case upToDate
    case updateAvailable
    case missing
    case offlineCached
}

struct RuleSetOverview: Sendable {
    let entries: [RuleSetEntry]
    let checkedAt: String

    var allUpToDate: Bool {
        !entries.isEmpty && entries.allSatisfy { $0.state == .upToDate }
    }
    var hasUpdate: Bool {
        entries.contains { $0.state == .updateAvailable || $0.state == .missing }
    }
}

// MARK: - AI Routing Panel Models (v2.7)
enum RightPaneTab: String, CaseIterable, Identifiable, Sendable {
    case checks = "安全体检"
    case routing = "AI 分流"
    var id: String { rawValue }
}

enum AIProviderID: String, CaseIterable, Identifiable, Sendable {
    case openai
    case anthropic
    case gemini

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .openai:    return "OpenAI · ChatGPT"
        case .anthropic: return "Anthropic · Claude"
        case .gemini:    return "Google · Gemini"
        }
    }

    var shortName: String {
        switch self {
        case .openai:    return "ChatGPT"
        case .anthropic: return "Claude"
        case .gemini:    return "Gemini"
        }
    }

    var plainSubtitle: String {
        switch self {
        case .openai:    return "ChatGPT / Codex / API"
        case .anthropic: return "Claude 网页 / CLI / KYC"
        case .gemini:    return "Gemini / AI Studio / AGY"
        }
    }

    var icon: String {
        switch self {
        case .openai:    return "bubble.left.and.text.bubble.right.fill"
        case .anthropic: return "sparkles"
        case .gemini:    return "wand.and.stars"
        }
    }

    var accentColor: Color {
        switch self {
        case .openai:    return Color(red: 0.19, green: 0.82, blue: 0.55)   // Emerald
        case .anthropic: return Color(red: 1.00, green: 0.65, blue: 0.20)   // Warm Amber
        case .gemini:    return Color(red: 0.39, green: 0.82, blue: 1.00)   // Ice Cyan
        }
    }

    var ruleSetKey: String {
        switch self {
        case .openai:    return "ai_openai"
        case .anthropic: return "ai_anthropic"
        case .gemini:    return "ai_gemini"
        }
    }

    var listFilename: String {
        switch self {
        case .openai:    return "openai.list"
        case .anthropic: return "anthropic.list"
        case .gemini:    return "google-gemini.list"
        }
    }

    var listURL: String {
        "https://raw.githubusercontent.com/MetaCubeX/meta-rules-dat/meta/geo/geosite/\(listFilename)"
    }
}

struct AIProbeVerdict: Sendable {
    let label: String
    let ok: Bool
    let detail: String
}

struct AppUpdateInfo: Sendable {
    let latestVersion: String
    let releaseURL: String
    let downloadURL: String
}

struct AIRoutingTrack: Identifiable, Sendable {
    let id: AIProviderID
    let domains: [String]
    let extraDomains: [String]
    let ipCidrs: [String]
    let processes: [String]
    let activeHosts: Set<String>
    let quicBlocked: Bool
    let stunBlocked: Bool
    let iCloudRelayBlocked: Bool
    let routeActive: Bool
    let probe: AIProbeVerdict?

    var allDomains: [String] {
        var seen = Set<String>()
        var merged: [String] = []
        for d in domains + extraDomains {
            let clean = d.lowercased()
            if !clean.isEmpty && seen.insert(clean).inserted {
                merged.append(clean)
            }
        }
        return merged
    }
}

struct RoutingDashboardSnapshot: Sendable {
    let tracks: [AIRoutingTrack]
    let aiExitName: String
    let aiExitIsDedicated: Bool
    let aiExitFailClosed: Bool
    let dailyExitName: String
    let clashOnline: Bool
    let totalActiveAIConns: Int
    let updatedAt: String
}

struct DomainRouteProbeResult: Sendable {
    let domain: String
    let routeTitle: String
    let exitTarget: String
    let matchedRule: String
    let accent: Color
}

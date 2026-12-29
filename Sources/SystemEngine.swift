import Foundation
import AppKit
import SwiftUI

struct ShellResult: Sendable {
    let code: Int32
    let stdout: String
    let stderr: String
}

enum SystemEngine {
    static let appVersion = "2.8.4"
    static let homeDir = FileManager.default.homeDirectoryForCurrentUser.path
    static let clashDir = "\(homeDir)/Library/Application Support/io.github.clash-verge-rev.clash-verge-rev"
    static let clashYamlPath = "\(clashDir)/clash-verge.yaml"
    static let clashConfigPath = "\(clashDir)/config.yaml"
    static let scriptJsPath = "\(clashDir)/profiles/Script.js"
    static let rulesetDir = "\(clashDir)/ruleset"
    static let wrapperPath = "\(homeDir)/.local/bin/claude"
    static let settingsJsonPath = "\(homeDir)/.claude/settings.json"
    static let backupRoot = "\(homeDir)/.ai-hydra-guard-backups"
    static let ipCacheDir = "\(backupRoot)/ip-cache"
    static let ipCacheTTL: TimeInterval = 1800 // 30 minutes local cache to prevent public API 429 rate-limits

    static let metaCubeXSources: [(label: String, filename: String, url: String)] = [
        ("OpenAI", "ai_openai.mrs", "https://raw.githubusercontent.com/MetaCubeX/meta-rules-dat/meta/geo/geosite/openai.mrs"),
        ("Anthropic", "ai_anthropic.mrs", "https://raw.githubusercontent.com/MetaCubeX/meta-rules-dat/meta/geo/geosite/anthropic.mrs"),
        ("Gemini", "ai_gemini.mrs", "https://raw.githubusercontent.com/MetaCubeX/meta-rules-dat/meta/geo/geosite/google-gemini.mrs")
    ]

    /// Check local MetaCubeX .mrs files against GitHub latest in parallel (read-only, 3x faster)
    static func checkMetaCubeXRemote(clashPort: String) -> RuleSetOverview {
        let fm = FileManager.default
        let useProxy = isPortOpen("127.0.0.1", port: clashPort)
        let proxyArgs = useProxy ? ["-x", "http://127.0.0.1:\(clashPort)"] : []
        let df = DateFormatter()
        df.dateFormat = "MM-dd HH:mm"

        let group = DispatchGroup()
        let lock = NSLock()
        var results = Array<RuleSetEntry?>(repeating: nil, count: metaCubeXSources.count)

        for (idx, src) in metaCubeXSources.enumerated() {
            group.enter()
            DispatchQueue.global(qos: .userInitiated).async {
                defer { group.leave() }
                let p = "\(rulesetDir)/\(src.filename)"
                let localData = fm.contents(atPath: p)
                let localBytes = localData?.count ?? 0
                let modDate = (try? fm.attributesOfItem(atPath: p)[.modificationDate] as? Date)
                let localDf = DateFormatter()
                localDf.dateFormat = "MM-dd HH:mm"
                let modStr = modDate.map { localDf.string(from: $0) } ?? "未缓存"

                let tmpPath = "\(NSTemporaryDirectory())hydraguard_chk_\(UUID().uuidString)_\(src.filename)"
                let r = run("/usr/bin/curl", ["-fsSL", "--max-time", "8"] + proxyArgs + [src.url, "-o", tmpPath], timeout: 10)
                let remoteData = (r.code == 0) ? fm.contents(atPath: tmpPath) : nil
                try? fm.removeItem(atPath: tmpPath)

                let state: RuleSyncState
                if localData == nil || localBytes == 0 {
                    state = .missing
                } else if let rem = remoteData, !rem.isEmpty {
                    state = (rem == localData) ? .upToDate : .updateAvailable
                } else {
                    state = .offlineCached
                }

                let entry = RuleSetEntry(
                    id: src.filename,
                    label: src.label,
                    localBytes: localBytes,
                    updatedAt: modStr,
                    state: state
                )
                lock.lock()
                results[idx] = entry
                lock.unlock()
            }
        }
        group.wait()
        return RuleSetOverview(entries: results.compactMap { $0 }, checkedAt: df.string(from: Date()))
    }

    // MARK: - Subprocess Helper (Deadlock-Free Pipe Drain)
    static func run(_ executable: String, _ args: [String], timeout: TimeInterval = 12) -> ShellResult {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = args

        let outPipe = Pipe()
        let errPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = errPipe

        do {
            try process.run()
        } catch {
            return ShellResult(code: -1, stdout: "", stderr: error.localizedDescription)
        }

        // Drain stdout & stderr concurrently so >64KB outputs can NEVER deadlock the pipe buffer
        let ioGroup = DispatchGroup()
        var outData = Data()
        var errData = Data()

        ioGroup.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            outData = outPipe.fileHandleForReading.readDataToEndOfFile()
            ioGroup.leave()
        }
        ioGroup.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            errData = errPipe.fileHandleForReading.readDataToEndOfFile()
            ioGroup.leave()
        }

        let deadline = Date().addingTimeInterval(timeout)
        while process.isRunning && Date() < deadline {
            Thread.sleep(forTimeInterval: 0.04)
        }
        if process.isRunning {
            process.terminate()
            _ = ioGroup.wait(timeout: .now() + 0.5)
            return ShellResult(code: 124, stdout: String(data: outData, encoding: .utf8) ?? "", stderr: "Timeout")
        }

        _ = ioGroup.wait(timeout: .now() + 2.0)
        return ShellResult(
            code: process.terminationStatus,
            stdout: String(data: outData, encoding: .utf8) ?? "",
            stderr: String(data: errData, encoding: .utf8) ?? ""
        )
    }

    static func runShell(_ command: String, timeout: TimeInterval = 12) -> ShellResult {
        run("/bin/zsh", ["-lc", command], timeout: timeout)
    }

    // MARK: - Smart One-Line Proxy Parser
    /// Supports:
    /// - host:port:user:pass
    /// - socks5://user:pass@host:port / http://user:pass@host:port
    static func parseProxyLine(_ raw: String) -> (server: String, port: String, user: String, pass: String, warnedHTTPPort: Bool)? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        // Format 1: scheme://user:pass@host:port (supports socks5, socks5h, http, https)
        if trimmed.contains("://"), let url = URL(string: trimmed), let host = url.host, let port = url.port,
           (1...65535).contains(port) {
            let user = url.user ?? ""
            let pass = url.password ?? ""
            let portStr = String(port)
            let warned = (portStr == "12323")
            return (host, warned ? "12324" : portStr, user, pass, warned)
        }

        // Format 2: host:port:user:pass
        let parts = trimmed.split(separator: ":", maxSplits: 3, omittingEmptySubsequences: false).map {
            String($0).trimmingCharacters(in: .whitespaces)
        }
        if parts.count == 4, !parts[0].isEmpty, let portInt = Int(parts[1]), (1...65535).contains(portInt) {
            let warned = (portInt == 12323)
            return (parts[0], warned ? "12324" : String(portInt), parts[2], parts[3], warned)
        }
        return nil
    }

    // MARK: - Auto-Detect Current Machine Config (100% Read-Only)
    static func detectCurrentConfig() -> ISPConfig {
        var cfg = ISPConfig()

        // 1. Read existing Script.js ISP details if present
        if let scriptTxt = try? String(contentsOfFile: scriptJsPath, encoding: .utf8) {
            if let s = firstCapture(#""server"\s*:\s*"([^"]+)""#, in: scriptTxt) { cfg.server = s }
            if let p = firstCapture(#""port"\s*:\s*(\d+)"#, in: scriptTxt) { cfg.port = p }
            if let u = firstCapture(#""username"\s*:\s*"([^"]+)""#, in: scriptTxt) { cfg.username = u }
            if let pw = firstCapture(#""password"\s*:\s*"([^"]+)""#, in: scriptTxt) { cfg.password = pw }
        }

        // 2. Detect Clash mixed-port from config.yaml or clash-verge.yaml
        for p in [clashYamlPath, clashConfigPath] {
            if let txt = try? String(contentsOfFile: p, encoding: .utf8),
               let mp = firstCapture(#"(?m)^mixed-port:\s*(\d+)"#, in: txt) {
                cfg.clashPort = mp
                break
            }
        }

        // 3. Detect timezone from existing settings.json or wrapper
        if let data = FileManager.default.contents(atPath: settingsJsonPath),
           let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let env = obj["env"] as? [String: Any],
           let tz = env["TZ"] as? String, !tz.isEmpty {
            cfg.timezone = tz
        } else if let wrapTxt = try? String(contentsOfFile: wrapperPath, encoding: .utf8),
                  let tz = firstCapture(#"TZ="([^"]+)""#, in: wrapTxt) {
            cfg.timezone = tz
        }

        // 4. Detect real claude binary path (never pointing to ~/.local/bin/claude itself!)
        cfg.realClaudePath = detectRealClaudeBinary()

        // 5. Detect active network service (prefer Wi-Fi or whichever has an IPv4 address)
        cfg.activeNetworkService = detectActiveNetworkService()

        return cfg
    }

    static func detectRealClaudeBinary() -> String {
        // First inspect existing wrapper exec target if valid (supports both quoted & unquoted exec paths)
        if let wrapTxt = try? String(contentsOfFile: wrapperPath, encoding: .utf8),
           let target = firstCapture(#"exec\s+"?([^"\s]+)"?\s+"\$@""#, in: wrapTxt),
           target != wrapperPath, FileManager.default.isExecutableFile(atPath: target) {
            return target
        }

        // Otherwise check common install paths & `which -a claude`
        let candidates = [
            "/opt/homebrew/bin/claude",
            "/usr/local/bin/claude",
            "\(homeDir)/.npm-global/bin/claude",
            "\(homeDir)/.bun/bin/claude"
        ]
        for c in candidates where c != wrapperPath && FileManager.default.isExecutableFile(atPath: c) {
            return c
        }

        let res = runShell("which -a claude 2>/dev/null")
        for line in res.stdout.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty && trimmed != wrapperPath && FileManager.default.isExecutableFile(atPath: trimmed) {
                return trimmed
            }
        }
        return "/opt/homebrew/bin/claude"
    }

    static func detectActiveNetworkService() -> String {
        let listRes = run("/usr/sbin/networksetup", ["-listallnetworkservices"])
        let services = listRes.stdout
            .components(separatedBy: .newlines)
            .dropFirst()
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && !$0.hasPrefix("*") }

        for svc in services {
            let info = run("/usr/sbin/networksetup", ["-getinfo", svc]).stdout
            if info.contains("IP address:") && !info.contains("IP address: none") {
                return svc
            }
        }
        return services.contains("Wi-Fi") ? "Wi-Fi" : (services.first ?? "Wi-Fi")
    }

    private struct CachedIPReport: Codable {
        let cachedAt: Date
        let report: IPPurityReport
    }

    private static func ipCachePath(for ip: String) -> String {
        let safe = ip.replacingOccurrences(of: "[^0-9A-Za-z._-]", with: "_", options: .regularExpression)
        return "\(ipCacheDir)/\(safe).json"
    }

    // MARK: - Multi-Source IP Purity & Fraud Score Report (Parallel + 30-Min Local Cache)
    static func fetchIPPurityReport(_ ip: String, clashPort: String, forceRefresh: Bool = false) -> Result<IPPurityReport, Error> {
        let cleanIP = ip.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanIP.isEmpty else {
            return .failure(NSError(domain: "AIHydraGuard", code: 1, userInfo: [NSLocalizedDescriptionKey: "请先填写静态住宅 IP 地址"]))
        }

        // 30-minute local cache (bypassed on manual refresh button) to avoid 429 rate-limits & speed up startup
        let cacheFile = ipCachePath(for: cleanIP)
        if !forceRefresh,
           let cachedData = FileManager.default.contents(atPath: cacheFile),
           let cached = try? JSONDecoder().decode(CachedIPReport.self, from: cachedData),
           Date().timeIntervalSince(cached.cachedAt) < ipCacheTTL {
            return .success(cached.report)
        }

        let useProxy = isPortOpen("127.0.0.1", port: clashPort)
        let proxyArgs = useProxy ? ["-x", "http://127.0.0.1:\(clashPort)"] : []

        let group = DispatchGroup()
        var r1 = ShellResult(code: -1, stdout: "", stderr: "")
        var r2 = ShellResult(code: -1, stdout: "", stderr: "")
        var r3 = ShellResult(code: -1, stdout: "", stderr: "")

        group.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            let ipApiURL = "http://ip-api.com/json/\(cleanIP)?fields=status,message,country,countryCode,regionName,city,zip,timezone,isp,org,as,reverse,mobile,proxy,hosting,query"
            r1 = run("/usr/bin/curl", ["-sS", "--max-time", "8"] + proxyArgs + [ipApiURL], timeout: 10)
            group.leave()
        }
        group.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            let pcURL = "https://proxycheck.io/v2/\(cleanIP)?vpn=1&asn=1&risk=1"
            r2 = run("/usr/bin/curl", ["-sS", "--max-time", "8"] + proxyArgs + [pcURL], timeout: 10)
            group.leave()
        }
        group.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            let scURL = "https://scamalytics.com/ip/\(cleanIP)"
            r3 = run("/usr/bin/curl", ["-sS", "--max-time", "8", "-A", "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)"] + proxyArgs + [scURL], timeout: 10)
            group.leave()
        }
        group.wait()

        // 1. Parse ip-api.com
        guard r1.code == 0, let d1 = r1.stdout.data(using: .utf8),
              let j1 = try? JSONSerialization.jsonObject(with: d1) as? [String: Any],
              (j1["status"] as? String) == "success" else {
            let msg = r1.stderr.isEmpty ? "无法解析 IP 归属地，请检查网络或 IP 格式" : r1.stderr
            return .failure(NSError(domain: "AIHydraGuard", code: 2, userInfo: [NSLocalizedDescriptionKey: msg]))
        }

        // 2. Parse proxycheck.io
        var cidrRange = ""
        var pcProxy = false
        var pcType = ""
        var pcRisk: Int? = nil
        var pcLoc = ""
        var devIP: Int? = nil
        var devSub: Int? = nil
        var pcAsn = ""
        if r2.code == 0, let d2 = r2.stdout.data(using: .utf8),
           let j2 = try? JSONSerialization.jsonObject(with: d2) as? [String: Any],
           let entry = j2[cleanIP] as? [String: Any] {
            cidrRange = entry["range"] as? String ?? ""
            pcProxy = (entry["proxy"] as? String)?.lowercased() == "yes"
            pcType = entry["type"] as? String ?? ""
            pcRisk = entry["risk"] as? Int
            pcAsn = entry["asn"] as? String ?? ""
            let pcCity = entry["city"] as? String ?? ""
            let pcIso = entry["isocode"] as? String ?? ""
            if !pcIso.isEmpty { pcLoc = "[\(pcIso)] \(pcCity)" }
            if let devs = entry["devices"] as? [String: Any] {
                devIP = devs["address"] as? Int
                devSub = devs["subnet"] as? Int
            }
        }

        // 3. Parse scamalytics.com
        var scScore: Int? = nil
        var scRisk: String? = nil
        if r3.code == 0 {
            if let s = firstCapture(#""score"\s*:\s*"(\d+)""#, in: r3.stdout), let val = Int(s) {
                scScore = val
            }
            if let rk = firstCapture(#""risk"\s*:\s*"([^"]+)""#, in: r3.stdout) {
                scRisk = rk
            }
        }

        let country = j1["country"] as? String ?? "Unknown"
        let cc = j1["countryCode"] as? String ?? ""
        let region = j1["regionName"] as? String ?? ""
        let city = j1["city"] as? String ?? ""
        let zip = j1["zip"] as? String ?? ""
        let tz = j1["timezone"] as? String ?? "America/Los_Angeles"
        let isp = j1["isp"] as? String ?? ""
        let org = j1["org"] as? String ?? ""
        let asn = (j1["as"] as? String ?? "").isEmpty ? pcAsn : (j1["as"] as? String ?? "")
        let rdns = j1["reverse"] as? String ?? ""
        let hosting = j1["hosting"] as? Bool ?? false
        let ipApiProxy = j1["proxy"] as? Bool ?? false

        let report = IPPurityReport(
            ip: cleanIP,
            country: country,
            countryCode: cc,
            regionName: region,
            city: city,
            zip: zip,
            timezone: tz,
            asn: asn,
            cidrRange: cidrRange,
            isp: isp,
            org: org,
            rdns: rdns,
            hosting: hosting,
            ipApiProxy: ipApiProxy,
            proxyCheckProxy: pcProxy,
            proxyCheckType: pcType,
            proxyCheckRisk: pcRisk,
            scamalyticsScore: scScore,
            scamalyticsRisk: scRisk,
            ipApiLocation: "[\(cc)] \(city)",
            proxyCheckLocation: pcLoc.isEmpty ? "无数据" : pcLoc,
            devicesOnIP: devIP,
            devicesOnSubnet: devSub
        )
        try? FileManager.default.createDirectory(atPath: ipCacheDir, withIntermediateDirectories: true)
        if let encoded = try? JSONEncoder().encode(CachedIPReport(cachedAt: Date(), report: report)) {
            try? encoded.write(to: URL(fileURLWithPath: cacheFile), options: .atomic)
        }
        return .success(report)
    }

    // MARK: - Full 22-Item Streaming Live Inspection (3 Precise Pillars, Zero "Others")
    static func makePlaceholderItems(config: ISPConfig) -> [CheckItem] {
        let cPort = config.clashPort.isEmpty ? "7897" : config.clashPort
        let svc = config.activeNetworkService
        return [
            // 一、Clash 满血加强 (7)
            CheckItem(id: "clash_installed", category: .clashBoost, title: "Clash Verge Rev 已安装并运行", status: .checking, detail: "等待检测...", guidance: "", fixAction: nil),
            CheckItem(id: "local_port_proxy", category: .clashBoost, title: "本地代理端口 127.0.0.1:\(cPort) 与系统代理在线", status: .checking, detail: "等待检测...", guidance: "", fixAction: nil),
            CheckItem(id: "clash_mode_lan", category: .clashBoost, title: "规则模式（mode: rule）且关闭局域网代理", status: .checking, detail: "等待检测...", guidance: "", fixAction: nil),
            CheckItem(id: "clash_tun", category: .clashBoost, title: "TUN 模式开启（推荐 mixed 混合内核栈）", status: .checking, detail: "等待检测...", guidance: "", fixAction: nil),
            CheckItem(id: "clash_ipv6_dns", category: .clashBoost, title: "Clash IPv6 关闭 & DNS fake-ip 实测接管", status: .checking, detail: "等待检测...", guidance: "", fixAction: nil),
            CheckItem(id: "mac_ipv6", category: .clashBoost, title: "Mac 当前网卡（\(svc)）已关闭 IPv6", status: .checking, detail: "等待检测...", guidance: "", fixAction: nil),
            CheckItem(id: "clash_perf", category: .clashBoost, title: "Clash 性能调优（tcp-concurrent + keep-alive）", status: .checking, detail: "等待检测...", guidance: "", fixAction: nil),

            // 二、GPT / Gemini / Claude 公共 AI 配置 (7)
            CheckItem(id: "script_exists", category: .commonAI, title: "全局扩展脚本 Script.js 已配置", status: .checking, detail: "等待检测...", guidance: "", fixAction: nil),
            CheckItem(id: "ai_fail_closed", category: .commonAI, title: "AI 策略组严格 Fail-Closed（绝不直连）", status: .checking, detail: "等待检测...", guidance: "", fixAction: nil),
            CheckItem(id: "iproyal_socks5", category: .commonAI, title: "住宅出口锁定 SOCKS5（严禁切 IPRoyal HTTP:12323）", status: .checking, detail: "等待检测...", guidance: "", fixAction: nil),
            CheckItem(id: "ai_quic", category: .commonAI, title: "AI QUIC 拦截回落 + 浏览器/AI 精准 WebRTC 防漏", status: .checking, detail: "等待检测...", guidance: "", fixAction: nil),
            CheckItem(id: "metacubex_mrs", category: .commonAI, title: "MetaCubeX 每日自动更新规则集（.mrs 本地缓存）", status: .checking, detail: "等待检测...", guidance: "", fixAction: nil),
            CheckItem(id: "live_gpt", category: .commonAI, title: "实时实测：ChatGPT / OpenAI 命中独享静态住宅", status: .checking, detail: "等待检测...", guidance: "", fixAction: nil),
            CheckItem(id: "live_daily", category: .commonAI, title: "实时实测：日常流量走原有机场（不消耗住宅流量）", status: .checking, detail: "等待检测...", guidance: "", fixAction: nil),

            // 三、Claude 专属防封保护 (8)
            CheckItem(id: "extra_ai_rules", category: .claudeOnly, title: "Anthropic 官方 IP 段 + CLI 进程兜底 + Persona KYC 规则", status: .checking, detail: "等待检测...", guidance: "", fixAction: nil),
            CheckItem(id: "live_claude", category: .claudeOnly, title: "实时实测：Claude 命中独享静态住宅", status: .checking, detail: "等待检测...", guidance: "", fixAction: nil),
            CheckItem(id: "claude_wrapper_path", category: .claudeOnly, title: "外层硬熔断脚本排在 PATH 第一顺位", status: .checking, detail: "等待检测...", guidance: "", fixAction: nil),
            CheckItem(id: "claude_wrapper_lock", category: .claudeOnly, title: "外层包装脚本已加 macOS 防覆盖锁（uchg）", status: .checking, detail: "等待检测...", guidance: "", fixAction: nil),
            CheckItem(id: "claude_settings_env", category: .claudeOnly, title: "内层 ~/.claude/settings.json 环境变量完好且无中转残留", status: .checking, detail: "等待检测...", guidance: "", fixAction: nil),
            CheckItem(id: "claude_auth", category: .claudeOnly, title: "Claude CLI 官方登录态（firstParty）", status: .checking, detail: "等待检测...", guidance: "", fixAction: nil),
            CheckItem(id: "hygiene_keychain", category: .claudeOnly, title: "macOS 钥匙串无旧 Claude 桌面端凭证残留（Claude Safe Storage）", status: .checking, detail: "等待检测...", guidance: "", fixAction: nil),
            CheckItem(id: "hygiene_cache", category: .claudeOnly, title: "本机无旧 Claude 残留、指纹锁及高危轮询软件", status: .checking, detail: "等待检测...", guidance: "", fixAction: nil)
        ]
    }

    static func runAllChecks(config: ISPConfig, onItem: (@Sendable (CheckItem) -> Void)? = nil) -> [CheckItem] {
        var items: [CheckItem] = []
        func emit(_ item: CheckItem) {
            items.append(item)
            onItem?(item)
        }
        let fm = FileManager.default
        let yamlTxt = (try? String(contentsOfFile: clashYamlPath, encoding: .utf8)) ?? ""
        let scriptTxt = (try? String(contentsOfFile: scriptJsPath, encoding: .utf8)) ?? ""
        let clashInstalled = fm.fileExists(atPath: "/Applications/Clash Verge.app")
        let expectedIP = firstCapture(#""server"\s*:\s*"(\d+\.\d+\.\d+\.\d+)""#, in: scriptTxt) ?? config.server
        let cPort = config.clashPort.isEmpty ? "7897" : config.clashPort
        let portAlive = isPortOpen("127.0.0.1", port: cPort)

        // --- Group 1: Clash 满血加强 (7) ---
        let clashRunning = !run("/usr/bin/pgrep", ["-x", "clash-verge"]).stdout.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        emit(CheckItem(
            id: "clash_installed",
            category: .clashBoost,
            title: "Clash Verge Rev 已安装并运行",
            status: (clashInstalled && clashRunning) ? .pass : .fail,
            detail: clashRunning ? "运行中 · 端口 \(cPort)" : (clashInstalled ? "已安装但未启动" : "未在 /Applications 检测到 Clash Verge.app"),
            guidance: "请先安装并启动 Clash Verge Rev，并导入你自己的常规机场订阅。",
            fixAction: clashInstalled ? .openClashVerge : nil
        ))

        let scProxy = run("/usr/sbin/scutil", ["--proxy"]).stdout
        let sysProxyOk = scProxy.contains("HTTPEnable : 1") && scProxy.contains("HTTPPort : \(cPort)")
        emit(CheckItem(
            id: "local_port_proxy",
            category: .clashBoost,
            title: "本地代理端口 127.0.0.1:\(cPort) 与系统代理在线",
            status: (portAlive && sysProxyOk) ? .pass : .fail,
            detail: "端口 \(cPort)=\(portAlive ? "监听中" : "未监听") · 系统代理=\(sysProxyOk ? "已开启" : "未开启")",
            guidance: "请确保 Clash Verge Rev 已启动且开启「系统代理」与混合端口 \(cPort)。",
            fixAction: .openClashVerge
        ))

        let modeRule = regexMatch(#"(?m)^mode:\s*rule\b"#, in: yamlTxt)
        let liveAllowLan = getLiveAllowLan()
        let allowLanOff = (liveAllowLan != nil) ? (liveAllowLan == false) : regexMatch(#"(?m)^allow-lan:\s*false\b"#, in: yamlTxt)
        emit(CheckItem(
            id: "clash_mode_lan",
            category: .clashBoost,
            title: "规则模式（mode: rule）且关闭局域网代理",
            status: (modeRule && allowLanOff) ? .pass : (liveAllowLan == true && modeRule ? .warn : .fail),
            detail: liveAllowLan == true
                ? "mode=\(modeRule ? "rule" : "非rule") · allow-lan=true（手机 KYC 临时共享中）"
                : "mode=\(modeRule ? "rule" : "非rule") · allow-lan=\(allowLanOff ? "false" : "true/缺失")",
            guidance: liveAllowLan == true
                ? "当前开启了手机临时 KYC 局域网共享，过完 KYC 后请去「填写 / 改专线 → 第 4 步」点一键关闭并还原。"
                : "点击右侧按钮可自动改为「规则模式（mode: rule）」并关闭局域网代理（allow-lan: false）。",
            fixAction: liveAllowLan == true ? nil : .applyClashConfig
        ))

        let tunBlk = firstCapture(#"(?m)^tun:\n((?:  .*\n)+)"#, in: yamlTxt) ?? ""
        let tunEnabled = tunBlk.contains("enable: true") && tunBlk.contains("auto-route: true") && tunBlk.contains("any:53")
        let tunMixed = tunBlk.contains("stack: mixed")
        emit(CheckItem(
            id: "clash_tun",
            category: .clashBoost,
            title: "TUN 模式开启（推荐 mixed 混合内核栈）",
            status: (tunEnabled && tunMixed) ? .pass : (tunEnabled ? .warn : .fail),
            detail: "TUN=\(tunEnabled ? "开启" : "未开") · stack=\(tunMixed ? "mixed" : (tunBlk.contains("gvisor") ? "gvisor(旧)" : "未知"))",
            guidance: tunEnabled ? "TUN 已开，建议升级为 mixed 栈提升 TCP 性能与稳定性。" : "必须在 Clash Verge 设置中开启「TUN 模式」，接管 CLI、桌面端与 UDP 流量。",
            fixAction: tunEnabled ? .applyClashConfig : .openClashVerge
        ))

        let ipv6Off = regexMatch(#"(?m)^ipv6:\s*false\b"#, in: yamlTxt)
        let dnsBlk = firstCapture(#"(?m)^dns:\n((?:  .*\n)+)"#, in: yamlTxt) ?? ""
        let dnsCfgOk = dnsBlk.contains("enhanced-mode: fake-ip") && dnsBlk.contains("ipv6: false")
        let fakeIPProbe = probeFakeIPDNS()
        let dnsLiveOk = fakeIPProbe.isFakeIP
        let dnsStatus: CheckStatus = (ipv6Off && dnsCfgOk && dnsLiveOk) ? .pass : ((ipv6Off && dnsCfgOk) ? .warn : .fail)
        emit(CheckItem(
            id: "clash_ipv6_dns",
            category: .clashBoost,
            title: "Clash IPv6 关闭 & DNS fake-ip 实测接管",
            status: dnsStatus,
            detail: "ipv6=\(ipv6Off ? "false" : "true") · fake-ip配置=\(dnsCfgOk) · 实测解析=\(fakeIPProbe.resolvedIP.isEmpty ? "未命中" : fakeIPProbe.resolvedIP)\(dnsLiveOk ? "(已接管)" : "(非fake-ip)")",
            guidance: (ipv6Off && dnsCfgOk && !dnsLiveOk)
                ? "配置已写 fake-ip，但系统 DNS 解析未落入 198.18.x.x 段——请确认 Clash TUN 模式已开启并接管系统 DNS。"
                : "点击右侧一键写入配置并重载 Clash，关闭 IPv6 并开启 fake-ip 实测接管防止 DNS 泄露。",
            fixAction: (ipv6Off && dnsCfgOk && !dnsLiveOk) ? .openClashVerge : .applyClashConfig
        ))

        let svc = config.activeNetworkService
        let wifiInfo = run("/usr/sbin/networksetup", ["-getinfo", svc]).stdout
        let wifiV6Off = wifiInfo.contains("IPv6: Off")
        emit(CheckItem(
            id: "mac_ipv6",
            category: .clashBoost,
            title: "Mac 当前网卡（\(svc)）已关闭 IPv6",
            status: wifiV6Off ? .pass : .fail,
            detail: wifiV6Off ? "\(svc): IPv6: Off" : "\(svc) 当前未关闭 IPv6（切手机 5G 热点易泄露国内 IPv6）",
            guidance: "点击右侧「一键关 IPv6」（可能弹出系统管理员密码确认）彻底封死 IPv6 旁路。",
            fixAction: .disableWifiIPv6
        ))

        let tcpConc = regexMatch(#"(?m)^tcp-concurrent:\s*true\b"#, in: yamlTxt)
        let keepAlive = regexMatch(#"(?m)^keep-alive-interval:\s*15\b"#, in: yamlTxt)
        emit(CheckItem(
            id: "clash_perf",
            category: .clashBoost,
            title: "Clash 性能调优（tcp-concurrent + keep-alive）",
            status: (tcpConc && keepAlive) ? .pass : .warn,
            detail: "tcp-concurrent=\(tcpConc) · keep-alive=\(keepAlive ? "15s/60s" : "默认")",
            guidance: "一键写入全局扩展脚本并重载 Clash，即可开启并发竞速建连与长连接保活。",
            fixAction: .applyClashConfig
        ))

        // --- Group 2: GPT / Gemini / Claude 公共 AI 配置 (7) ---
        let hasScript = scriptTxt.contains("AI Hydra Guard") || scriptTxt.contains("🤖 AI（GPT / Claude / Gemini）")
        let hasDedicatedIP = !expectedIP.isEmpty
        emit(CheckItem(
            id: "script_exists",
            category: .commonAI,
            title: "全局扩展脚本 Script.js 已配置",
            status: hasScript ? .pass : .fail,
            detail: hasScript
                ? (hasDedicatedIP ? "静态住宅 IP: \(expectedIP)" : "已部署 AI 通用加固脚本（当前使用原有 VPN 节点）")
                : "尚未写入全局扩展脚本",
            guidance: "点击右侧「写入 Clash 配置」即可一键生成并启用（无需独享 IP 也能用；填了独享 IP 自动开启专线模式）。",
            fixAction: .applyClashConfig
        ))

        let aiGrpBlk = firstCapture(#"(?m)^\s*-\s*name:\s*🤖 AI（GPT / Claude / Gemini）\n((?:[ \t]+.*\n)+?)(?=^\s*-\s*name:|\z)"#, in: yamlTxt) ?? ""
        let aiProxies = allCaptures(#"(?m)^\s*-\s*(.+)$"#, in: aiGrpBlk).map { $0.trimmingCharacters(in: .whitespaces) }
        let aiStrictDedicated = aiProxies.count == 2 && aiProxies.contains("REJECT") && aiProxies.contains(where: { $0.contains("IPRoyal") || $0.contains("静态住宅") })
        let aiSafeVPNOnly = !hasDedicatedIP && !aiProxies.isEmpty && aiProxies.contains("REJECT") && !aiProxies.contains("DIRECT")
        emit(CheckItem(
            id: "ai_fail_closed",
            category: .commonAI,
            title: "AI 策略组严格 Fail-Closed（绝不直连）",
            status: (aiStrictDedicated || aiSafeVPNOnly) ? .pass : .fail,
            detail: aiProxies.isEmpty
                ? "未检测到 🤖 AI 策略组（请写入并重载 Clash）"
                : (hasDedicatedIP ? "当前节点: \(aiProxies.joined(separator: ", "))" : "VPN 隔离模式 · \(aiProxies.count) 个候选节点（含 REJECT、无 DIRECT）"),
            guidance: "AI 组绝不能出现 DIRECT 直连，断流必须 REJECT 熔断；配置独享 IP 后自动锁定 [住宅 IP, REJECT]。",
            fixAction: .applyClashConfig
        ))

        // Match the entire YAML proxy item regardless of key serialization order
        let iprBlk = firstCapture(#"(?m)(^-\s+(?:(?!(?:^-\s+|\n\S))[\s\S])*?dialer-proxy:\s*🤖 AI · 前置中继（连IPRoyal）(?:(?!(?:^-\s+|\n\S))[\s\S])*)"#, in: yamlTxt)
            ?? firstCapture(#"(- [^\n]*dialer-proxy: 🤖 AI · 前置中继（连IPRoyal）[\s\S]{0,420})"#, in: yamlTxt)
            ?? ""
        let socksLocked = iprBlk.contains("type: socks5") && !iprBlk.contains("port: 12323")
        if hasDedicatedIP {
            emit(CheckItem(
                id: "iproyal_socks5",
                category: .commonAI,
                title: "住宅出口锁定 SOCKS5（严禁切 IPRoyal HTTP:12323）",
                status: socksLocked ? .pass : .fail,
                detail: socksLocked ? "SOCKS5 链式前置已挂载（避开 12323 中断坑）" : "未检测到 SOCKS5 链式前置或误配了 12323 HTTP 端口",
                guidance: "实测 IPRoyal HTTP 12323 连 Claude 报 SSL_ERROR_SYSCALL、连 Gemini 报 CONNECT aborted，必须锁定 SOCKS5 (12324)。",
                fixAction: .applyClashConfig
            ))
        } else {
            emit(CheckItem(
                id: "iproyal_socks5",
                category: .commonAI,
                title: "独享住宅出口（可选升级，当前走 VPN 节点）",
                status: .pass,
                detail: "未启用独享 IP，当前走原有 VPN 节点（如需更高 Claude 防封可在左侧可选升级）",
                guidance: "独享静态住宅 IP 为可选项；如购买了 IPRoyal，切记锁定 SOCKS5 (12324) 避开 HTTP (12323)。",
                fixAction: nil
            ))
        }

        let quicOk = ["ai_openai", "ai_anthropic", "ai_gemini"].allSatisfy {
            yamlTxt.contains("AND,((NETWORK,UDP),(DST-PORT,443),(RULE-SET,\($0))),REJECT")
        }
        let stunScopedOk = yamlTxt.contains("AND,((NETWORK,UDP),(DST-PORT,3478),(PROCESS-NAME-REGEX,") &&
                           yamlTxt.contains("AND,((NETWORK,UDP),(DST-PORT,19302),(PROCESS-NAME-REGEX,")
        emit(CheckItem(
            id: "ai_quic",
            category: .commonAI,
            title: "AI QUIC 拦截回落 + 浏览器/AI 精准 WebRTC 防漏",
            status: (quicOk && stunScopedOk) ? .pass : .warn,
            detail: (quicOk && stunScopedOk)
                ? "QUIC (UDP 443) 回落 + 仅限浏览器/AI 进程 STUN (3478/19302) 拦截（零误伤微信/会议）"
                : (quicOk ? "QUIC 已启用，建议一键升级为进程级精准 WebRTC 防漏（放行微信/飞书/腾讯会议/Zoom）" : "尚未配置 AI QUIC 拦截与精准 WebRTC 防泄露规则"),
            guidance: "拦截双层代理下的 UDP 443（毫秒级回落稳定 TCP HTTP/2），同时仅针对浏览器、指纹浏览器与 AI 客户端拦截 UDP 3478/19302，彻底放行微信、飞书、腾讯会议与 Zoom 桌面端。",
            fixAction: .applyClashConfig
        ))

        let mrsInfo = checkMetaCubeXLocal(yamlTxt: yamlTxt)
        emit(CheckItem(
            id: "metacubex_mrs",
            category: .commonAI,
            title: "MetaCubeX 每日自动更新规则集（.mrs 本地缓存）",
            status: mrsInfo.ok ? .pass : .fail,
            detail: mrsInfo.detail,
            guidance: "点击右侧一键从 GitHub (MetaCubeX/meta-rules-dat) 同步最新 .mrs 规则集。",
            fixAction: .syncMetaCubeX
        ))

        let skipDetail = "Clash 端口 \(cPort) 未启动，跳过实时测速"
        let skipGuidance = "先启动 Clash Verge Rev，再点击「重新自检」。"
        let blockedLocs: Set<String> = ["CN", "HK", "MO", "RU", ""]

        if portAlive {
            let gptTr = traceEndpoint("https://chatgpt.com/cdn-cgi/trace", clashPort: cPort)
            let gptIP = gptTr["ip"] ?? ""
            let gptLoc = gptTr["loc"] ?? ""
            let gptOk = hasDedicatedIP
                ? (gptIP == expectedIP && !blockedLocs.contains(gptLoc))
                : (!gptIP.isEmpty && !blockedLocs.contains(gptLoc))
            emit(CheckItem(
                id: "live_gpt",
                category: .commonAI,
                title: hasDedicatedIP ? "实时实测：ChatGPT / OpenAI 命中独享静态住宅" : "实时实测：ChatGPT / OpenAI 走合规海外节点",
                status: gptOk ? .pass : .fail,
                detail: formatTrace(gptTr),
                guidance: hasDedicatedIP
                    ? "未命中预期独享静态住宅 IP（或出口在受限地区），请确认 MetaCubeX ai_openai 规则集已加载并重载 Clash。"
                    : "ChatGPT 出口异常或落在不支持地区（如 CN/HK），请在 Clash「🤖 AI」组选美/日/英/新等合规节点。",
                fixAction: .reloadClash
            ))

            let dailyTr = traceEndpoint("https://www.cloudflare.com/cdn-cgi/trace", clashPort: cPort)
            let dailyIP = dailyTr["ip"] ?? ""
            let dailyOk = hasDedicatedIP
                ? (!dailyIP.isEmpty && dailyIP != expectedIP)
                : !dailyIP.isEmpty
            emit(CheckItem(
                id: "live_daily",
                category: .commonAI,
                title: hasDedicatedIP ? "实时实测：日常流量走原有机场（不消耗住宅流量）" : "实时实测：日常代理出口连通正常",
                status: dailyOk ? .pass : .warn,
                detail: formatTrace(dailyTr),
                guidance: hasDedicatedIP
                    ? "若日常流量也显示你的住宅 IP，说明你可能误切了「全局模式」或把住宅节点选到了日常 Proxies 组。"
                    : "当前日常代理出口连接异常，请检查 Clash 节点是否可用。",
                fixAction: .openClashVerge
            ))
        } else {
            emit(CheckItem(id: "live_gpt", category: .commonAI, title: "实时实测：ChatGPT / OpenAI 出口连通", status: .fail, detail: skipDetail, guidance: skipGuidance, fixAction: .openClashVerge))
            emit(CheckItem(id: "live_daily", category: .commonAI, title: "实时实测：日常代理出口连通", status: .fail, detail: skipDetail, guidance: skipGuidance, fixAction: .openClashVerge))
        }

        // --- Group 3: Claude 专属防封保护 (6) ---
        let extraRulesOk = ["160.79.104.0/23", "PROCESS-NAME,claude", "PROCESS-NAME,Gemini", "withpersona.com"].allSatisfy { yamlTxt.contains($0) }
        emit(CheckItem(
            id: "extra_ai_rules",
            category: .claudeOnly,
            title: "Anthropic 官方 IP 段 + CLI 进程兜底 + Persona KYC 规则",
            status: extraRulesOk ? .pass : .fail,
            detail: extraRulesOk ? "官方 CIDR + claude/Gemini/Codex 进程 + withpersona.com 齐全" : "缺少部分兜底规则",
            guidance: "一键写入完整版 Script.js 并重载 Clash 即可补全。",
            fixAction: .applyClashConfig
        ))

        if portAlive {
            let claudeTr = traceEndpoint("https://claude.ai/cdn-cgi/trace", clashPort: cPort)
            let claudeIP = claudeTr["ip"] ?? ""
            let claudeLoc = claudeTr["loc"] ?? ""
            let claudeOk = hasDedicatedIP
                ? (claudeIP == expectedIP && !blockedLocs.contains(claudeLoc))
                : (!claudeIP.isEmpty && !blockedLocs.contains(claudeLoc))
            emit(CheckItem(
                id: "live_claude",
                category: .claudeOnly,
                title: hasDedicatedIP ? "实时实测：Claude 命中独享静态住宅" : "实时实测：Claude 走合规海外节点",
                status: claudeOk ? .pass : .fail,
                detail: formatTrace(claudeTr),
                guidance: hasDedicatedIP
                    ? "未命中预期独享静态住宅 IP（或出口在受限地区），请检查 Clash 是否在规则模式、🤖 AI 组是否选中住宅节点及前置是否连通。"
                    : "Claude 出口异常或落在不支持地区（如 CN/HK），请在 Clash「🤖 AI」组选美/日/英/新等合规节点。",
                fixAction: .reloadClash
            ))
        } else {
            emit(CheckItem(id: "live_claude", category: .claudeOnly, title: "实时实测：Claude 出口连通", status: .fail, detail: skipDetail, guidance: skipGuidance, fixAction: .openClashVerge))
        }

        let realClaudeExists = fm.isExecutableFile(atPath: config.realClaudePath) || fm.isExecutableFile(atPath: detectRealClaudeBinary())
        let whichOut = runShell("which claude 2>/dev/null").stdout.trimmingCharacters(in: .whitespacesAndNewlines)
        let whichOk = whichOut == wrapperPath
        let displayWhich = whichOut.replacingOccurrences(of: homeDir, with: "~")
        if !realClaudeExists && !fm.fileExists(atPath: wrapperPath) {
            let notInstalledDetail = "本机未安装 Claude Code CLI（如仅用网页版可忽略）"
            let notInstalledGuide = "仅在浏览器使用 Claude/ChatGPT/Gemini 时无需安装 CLI；如后续安装了 Claude Code 再点击一键加锁即可。"
            emit(CheckItem(id: "claude_wrapper_path", category: .claudeOnly, title: "外层硬熔断脚本排在 PATH 第一顺位", status: .warn, detail: notInstalledDetail, guidance: notInstalledGuide, fixAction: nil))
            emit(CheckItem(id: "claude_wrapper_lock", category: .claudeOnly, title: "外层包装脚本已加 macOS 防覆盖锁（uchg）", status: .warn, detail: notInstalledDetail, guidance: notInstalledGuide, fixAction: nil))
            emit(CheckItem(id: "claude_settings_env", category: .claudeOnly, title: "内层 ~/.claude/settings.json 环境变量完好且无中转残留", status: .warn, detail: notInstalledDetail, guidance: notInstalledGuide, fixAction: nil))
            emit(CheckItem(id: "claude_auth", category: .claudeOnly, title: "Claude CLI 官方登录态（firstParty）", status: .warn, detail: notInstalledDetail, guidance: notInstalledGuide, fixAction: nil))
        } else {
            emit(CheckItem(
                id: "claude_wrapper_path",
                category: .claudeOnly,
                title: "外层硬熔断脚本排在 PATH 第一顺位",
                status: whichOk ? .pass : .fail,
                detail: displayWhich.isEmpty ? "未检测到 claude 命令" : "命中: \(displayWhich)",
                guidance: "点击「部署硬熔断」自动生成防崩溃包装脚本并把 ~/.local/bin 写入 ~/.zshrc 最前。",
                fixAction: .applyClaudeGuard
            ))

            let lsFlags = fm.fileExists(atPath: wrapperPath) ? run("/bin/ls", ["-laO", wrapperPath]).stdout.trimmingCharacters(in: .whitespacesAndNewlines) : ""
            let lockOk = lsFlags.contains("uchg") && lsFlags.contains("-r-xr-xr-x")
            emit(CheckItem(
                id: "claude_wrapper_lock",
                category: .claudeOnly,
                title: "外层包装脚本已加 macOS 防覆盖锁（uchg）",
                status: lockOk ? .pass : .fail,
                detail: lockOk ? "已锁定 (-r-xr-xr-x uchg)，防官方安装器误覆盖" : (fm.fileExists(atPath: wrapperPath) ? "脚本存在但未上 uchg 防覆盖锁" : "包装脚本尚未创建"),
                guidance: "点击「部署硬熔断」自动加锁（chmod 555 + chflags uchg）。",
                fixAction: .applyClaudeGuard
            ))

            let settingsRes = checkSettingsJson(clashPort: cPort, expectedTZ: config.timezone)
            emit(CheckItem(
                id: "claude_settings_env",
                category: .claudeOnly,
                title: "内层 ~/.claude/settings.json 环境变量完好且无中转残留",
                status: settingsRes.status,
                detail: settingsRes.detail,
                guidance: settingsRes.status == .warn
                    ? "基础 6 项防漏已就绪，点右侧「部署硬熔断」一键补齐 LC_ALL=en_US.UTF-8 最高优先级英文区域兜底。"
                    : "确保包含 TZ、LANG/LC_ALL、\(cPort) 代理与 NO_PROXY，且清理残留的 ANTHROPIC_BASE_URL / AUTH_TOKEN。",
                fixAction: .applyClaudeGuard
            ))

            let authStatus = checkClaudeAuth()
            emit(CheckItem(
                id: "claude_auth",
                category: .claudeOnly,
                title: "Claude CLI 官方登录态（firstParty）",
                status: authStatus.status,
                detail: authStatus.detail,
                guidance: "首次登录请在终端运行 BROWSER=echo claude auth login --claudeai，将链接复制到 RoxyBrowser 授权，切勿在主力 Chrome 授权。",
                fixAction: nil
            ))
        }

        // Claude-only local hygiene (old Desktop Keychain + Desktop cache / device fingerprints / high-risk quota pollers)
        // Targeted lookup (5ms, never dumps full user Keychain!)
        let kcLookup = run("/usr/bin/security", ["find-generic-password", "-s", "Claude Safe Storage"], timeout: 5)
        let hasOldSafe = (kcLookup.code == 0)
        emit(CheckItem(
            id: "hygiene_keychain",
            category: .claudeOnly,
            title: "macOS 钥匙串无旧 Claude 桌面端凭证残留（Claude Safe Storage）",
            status: !hasOldSafe ? .pass : .fail,
            detail: hasOldSafe ? "检测到旧的 Claude Safe Storage 条目" : "干净（无旧桌面端钥匙串残留）",
            guidance: "点击右侧按钮安全删除旧的 Claude Safe Storage（不会影响现用 CLI 登录态）。",
            fixAction: .cleanOldKeychain
        ))

        let cachesDir = "\(homeDir)/Library/Caches"
        let oldCaches = ((try? fm.contentsOfDirectory(atPath: cachesDir)) ?? []).filter { $0.hasPrefix("com.anthropic.claudefordesktop") }
        let oldFingerprints = [
            "\(homeDir)/Library/Application Support/Claude/ant-device-registry.json",
            "\(homeDir)/Library/Application Support/Claude/ccd-ids.json",
            "\(homeDir)/.claude/.oauth_refresh.lock"
        ].filter { fm.fileExists(atPath: $0) }
        let procList = run("/bin/ps", ["-axco", "comm"], timeout: 3).stdout
        let uniquePollers = Array(Set(procList.components(separatedBy: .newlines).compactMap { raw -> String? in
            let name = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if name == "codexbar" || name.hasPrefix("codexbar ") { return "CodexBar" }
            if name == "openusage" || name.hasPrefix("openusage ") { return "OpenUsage" }
            if name == "orca" { return "Orca" }
            return nil
        })).sorted()

        var residueNotes: [String] = []
        if !oldCaches.isEmpty { residueNotes.append("桌面缓存(\(oldCaches.count))") }
        if !oldFingerprints.isEmpty { residueNotes.append("旧指纹/锁文件(\(oldFingerprints.map { URL(fileURLWithPath: $0).lastPathComponent }.joined(separator: ",")))") }
        if !uniquePollers.isEmpty { residueNotes.append("高频额度轮询(\(uniquePollers.joined(separator: ",")))") }

        let hygieneStatus: CheckStatus = residueNotes.isEmpty ? .pass : (!oldCaches.isEmpty || !oldFingerprints.isEmpty ? .fail : .warn)
        emit(CheckItem(
            id: "hygiene_cache",
            category: .claudeOnly,
            title: "本机无旧 Claude 残留、指纹锁及高危轮询软件",
            status: hygieneStatus,
            detail: residueNotes.isEmpty ? "干净（无旧桌面缓存、设备指纹、401 锁及高危轮询工具）" : "发现: \(residueNotes.joined(separator: " · "))",
            guidance: !uniquePollers.isEmpty && oldCaches.isEmpty && oldFingerprints.isEmpty
                ? "检测到第三方高频额度轮询工具（\(uniquePollers.joined(separator: ", "))），高频刷新 Claude OAuth 易触发风控，建议退出停用。"
                : "点击右侧按钮一键清理旧桌面端缓存、旧设备指纹（ant-device-registry / ccd-ids）与 401 死锁文件（保留现用登录态与 skills）。",
            fixAction: (!oldCaches.isEmpty || !oldFingerprints.isEmpty) ? .cleanDesktopCache : nil
        ))

        return items
    }

    // MARK: - Helpers for Inspection
    static func isPortOpen(_ host: String, port: String) -> Bool {
        run("/usr/bin/nc", ["-z", "-G", "1", host, port], timeout: 3).code == 0
    }

    static func traceEndpoint(_ url: String, clashPort: String) -> [String: String] {
        let res = run("/usr/bin/curl", ["-sS", "--max-time", "8", "-x", "http://127.0.0.1:\(clashPort)", url], timeout: 10)
        guard res.code == 0 else { return ["err": res.stderr.trimmingCharacters(in: .whitespacesAndNewlines)] }
        var dict: [String: String] = [:]
        for line in res.stdout.components(separatedBy: .newlines) {
            let parts = line.split(separator: "=", maxSplits: 1).map(String.init)
            if parts.count == 2 { dict[parts[0]] = parts[1] }
        }
        return dict
    }

    static func formatTrace(_ kv: [String: String]) -> String {
        if let err = kv["err"], !err.isEmpty { return "连接失败: \(err.prefix(80))" }
        let ip = kv["ip"] ?? "未知"
        let loc = kv["loc"] ?? "?"
        let colo = kv["colo"] ?? "?"
        return "ip=\(ip) · loc=\(loc) · colo=\(colo)"
    }

    static func checkMetaCubeXLocal(yamlTxt: String) -> (ok: Bool, detail: String) {
        let fm = FileManager.default
        let inYaml = ["ai_openai:", "ai_anthropic:", "ai_gemini:"].allSatisfy { yamlTxt.contains($0) }
        var sizes: [String] = []
        var filesOk = true
        for src in metaCubeXSources {
            let p = "\(rulesetDir)/\(src.filename)"
            if let attr = try? fm.attributesOfItem(atPath: p), let sz = attr[.size] as? Int, sz > 0 {
                sizes.append("\(src.filename)(\(sz)B)")
            } else {
                filesOk = false
                sizes.append("\(src.filename)(缺失)")
            }
        }
        return (inYaml && filesOk, sizes.joined(separator: " · "))
    }

    static func checkSettingsJson(clashPort: String, expectedTZ: String) -> (status: CheckStatus, detail: String) {
        guard let data = FileManager.default.contents(atPath: settingsJsonPath),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let env = obj["env"] as? [String: Any] else {
            return (.fail, "未找到 ~/.claude/settings.json 或未配置 env")
        }
        let proxyURL = "http://127.0.0.1:\(clashPort)"
        let required: [String: String] = [
            "TZ": expectedTZ,
            "LANG": "en_US.UTF-8",
            "HTTP_PROXY": proxyURL,
            "HTTPS_PROXY": proxyURL,
            "ALL_PROXY": proxyURL
        ]
        var missingCore: [String] = []
        for (k, v) in required {
            if (env[k] as? String) != v { missingCore.append(k) }
        }
        let noProxyVal = (env["NO_PROXY"] as? String) ?? ""
        if !noProxyVal.contains("127.0.0.1") || !noProxyVal.contains("localhost") {
            missingCore.append("NO_PROXY")
        }
        let hasRelay = env["ANTHROPIC_BASE_URL"] != nil || env["ANTHROPIC_AUTH_TOKEN"] != nil
        if hasRelay { missingCore.append("含中转站残留") }
        if !missingCore.isEmpty {
            return (.fail, "异常/缺失项: \(missingCore.joined(separator: ", "))")
        }

        if (env["LC_ALL"] as? String) != "en_US.UTF-8" {
            return (.warn, "基础 6 项防漏完好，建议一键补齐: LC_ALL=en_US.UTF-8")
        }
        return (.pass, "7 项防漏变量完好（TZ=\(expectedTZ) · LANG/LC_ALL · 代理 :\(clashPort) · 无中转残留）")
    }

    static func checkClaudeAuth() -> (status: CheckStatus, detail: String) {
        let bin = FileManager.default.isExecutableFile(atPath: wrapperPath) ? wrapperPath : detectRealClaudeBinary()
        guard FileManager.default.isExecutableFile(atPath: bin) else {
            return (.warn, "本机尚未安装 Claude Code CLI（如仅用网页版可忽略）")
        }
        let res = run(bin, ["auth", "status"], timeout: 8)
        guard res.code == 0, let data = res.stdout.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return (.warn, "尚未登录 Claude CLI（或 Clash 未运行触发了熔断拦截）")
        }
        let loggedIn = json["loggedIn"] as? Bool ?? false
        let provider = json["apiProvider"] as? String ?? "unknown"
        let plan = json["planTier"] as? String ?? "free"
        if loggedIn && provider == "firstParty" {
            return (.pass, "已登录官方账号 · plan=\(plan) · provider=\(provider)")
        }
        return (.warn, "未登录官方号（loggedIn=\(loggedIn), provider=\(provider)）")
    }

    // MARK: - Backup & Rollback
    static func createBackup() -> String? {
        let fm = FileManager.default
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyyMMdd-HHmmss"
        let stamp = fmt.string(from: Date())
        let dir = "\(backupRoot)/\(stamp)"
        do {
            try fm.createDirectory(atPath: dir, withIntermediateDirectories: true)
            let targets: [(src: String, name: String)] = [
                (scriptJsPath, "Script.js"),
                (clashConfigPath, "config.yaml"),
                (wrapperPath, "claude_wrapper"),
                (settingsJsonPath, "settings.json"),
                ("\(homeDir)/.zshrc", "zshrc"),
                ("\(homeDir)/.zshenv", "zshenv")
            ]
            for t in targets where fm.fileExists(atPath: t.src) {
                try? fm.copyItem(atPath: t.src, toPath: "\(dir)/\(t.name)")
            }
            return stamp
        } catch {
            return nil
        }
    }

    static func listBackups() -> [String] {
        let fm = FileManager.default
        guard let list = try? fm.contentsOfDirectory(atPath: backupRoot) else { return [] }
        let knownFiles = ["Script.js", "config.yaml", "claude_wrapper", "settings.json", "zshrc", "zshenv"]
        return list.filter { name in
            guard regexMatch(#"^\d{8}-\d{6}$"#, in: name) else { return false }
            let dir = "\(backupRoot)/\(name)"
            return knownFiles.contains { fm.fileExists(atPath: "\(dir)/\($0)") }
        }.sorted(by: >)
    }

    static func backupFiles(for stamp: String) -> [String] {
        let fm = FileManager.default
        let dir = "\(backupRoot)/\(stamp)"
        let knownFiles = ["Script.js", "config.yaml", "claude_wrapper", "settings.json", "zshrc", "zshenv"]
        return knownFiles.filter { fm.fileExists(atPath: "\(dir)/\($0)") }
    }

    static func formatBackupStamp(_ stamp: String) -> String {
        guard stamp.count == 15, stamp.contains("-") else { return stamp }
        let parts = stamp.split(separator: "-")
        guard parts.count == 2, parts[0].count == 8, parts[1].count == 6 else { return stamp }
        let d = String(parts[0])
        let t = String(parts[1])
        return "\(d.prefix(4))-\(d.dropFirst(4).prefix(2))-\(d.suffix(2)) \(t.prefix(2)):\(t.dropFirst(2).prefix(2)):\(t.suffix(2))"
    }

    static func restoreLatestBackup() -> Result<String, Error> {
        let backups = listBackups()
        guard let latest = backups.first else {
            return .failure(NSError(domain: "AIHydraGuard", code: 10, userInfo: [NSLocalizedDescriptionKey: "没有可还原的备份记录"]))
        }
        let dir = "\(backupRoot)/\(latest)"
        let fm = FileManager.default
        // Unlock wrapper before restoring
        _ = run("/usr/bin/chflags", ["nouchg", wrapperPath])
        let pairs: [(name: String, dst: String)] = [
            ("Script.js", scriptJsPath),
            ("config.yaml", clashConfigPath),
            ("claude_wrapper", wrapperPath),
            ("settings.json", settingsJsonPath),
            ("zshrc", "\(homeDir)/.zshrc"),
            ("zshenv", "\(homeDir)/.zshenv")
        ]
        var restored: [String] = []
        for p in pairs {
            let src = "\(dir)/\(p.name)"
            if fm.fileExists(atPath: src) {
                try? fm.removeItem(atPath: p.dst)
                try? fm.copyItem(atPath: src, toPath: p.dst)
                restored.append(p.name)
            }
        }
        if fm.fileExists(atPath: wrapperPath) {
            _ = run("/bin/chmod", ["555", wrapperPath])
            _ = run("/usr/bin/chflags", ["uchg", wrapperPath])
        }
        return .success("已从备份 \(latest) 还原：\(restored.joined(separator: ", "))")
    }

    // MARK: - Actions (Apply Configs & Fixes)
    /// Dedicated static residential IP is OPTIONAL:
    /// - If `config.isISPComplete` -> generates full dual-track Script.js with dedicated US residential SOCKS5 exit + Fail-Closed.
    /// - If IP fields are blank -> generates full Clash 满血加强 + AI 通用加固 + Claude 专属加固 using user's existing VPN nodes (no DIRECT)!
    static func applyClashConfig(config: ISPConfig) -> Result<String, Error> {
        if config.hasPartialISPInput {
            return .failure(NSError(domain: "AIHydraGuard", code: 20, userInfo: [NSLocalizedDescriptionKey: "你填写了部分独享 IP 信息，请补齐 IP/端口/用户名/密码，或清空后直接以「原有 VPN 模式」一键配置"]))
        }
        let useDedicatedIP = config.isISPComplete
        let portNum = Int(config.port.trimmingCharacters(in: .whitespaces)) ?? 12324
        if useDedicatedIP && portNum == 12323 {
            return .failure(NSError(domain: "AIHydraGuard", code: 21, userInfo: [NSLocalizedDescriptionKey: "已拦截：请使用 SOCKS5 端口（如 12324），不要使用 IPRoyal 的 HTTP 12323 端口"]))
        }
        _ = createBackup()

        let fm = FileManager.default
        let profilesDir = "\(clashDir)/profiles"
        do {
            try fm.createDirectory(atPath: profilesDir, withIntermediateDirectories: true)
            let js: String
            if useDedicatedIP {
                js = generateScriptJS(server: config.server.trimmingCharacters(in: .whitespaces),
                                      port: portNum,
                                      username: config.username.trimmingCharacters(in: .whitespaces),
                                      password: config.password.trimmingCharacters(in: .whitespaces),
                                      countryCode: config.countryCode)
            } else {
                js = generateVPNOnlyScriptJS()
            }
            try js.write(toFile: scriptJsPath, atomically: true, encoding: .utf8)

            // Patch config.yaml: ipv6: false, mode: rule, allow-lan: false, tun.stack: mixed
            if var cfgTxt = try? String(contentsOfFile: clashConfigPath, encoding: .utf8) {
                cfgTxt = cfgTxt.replacingOccurrences(of: #"(?m)^ipv6:\s*true\b"#, with: "ipv6: false", options: .regularExpression)
                cfgTxt = cfgTxt.replacingOccurrences(of: #"(?m)^mode:\s*(?:global|direct)\b"#, with: "mode: rule", options: .regularExpression)
                cfgTxt = cfgTxt.replacingOccurrences(of: #"(?m)^allow-lan:\s*true\b"#, with: "allow-lan: false", options: .regularExpression)
                cfgTxt = cfgTxt.replacingOccurrences(of: #"(?m)^(\s*)stack:\s*gvisor\b"#, with: "$1stack: mixed", options: .regularExpression)
                try cfgTxt.write(toFile: clashConfigPath, atomically: true, encoding: .utf8)
            }
            return .success(useDedicatedIP
                ? "已写入 Clash 独享专线脚本 Script.js 与满血调优（已自动备份旧配置）"
                : "已写入 Clash 满血调优 + AI 通用加固脚本（原有 VPN 模式，已自动备份旧配置）")
        } catch {
            return .failure(error)
        }
    }

    /// Generates Clash 满血加强 + AI 通用加固 + Claude 专属规则 WITHOUT requiring a dedicated static IP.
    static func generateVPNOnlyScriptJS() -> String {
        return """
/**
 * Generated by AI Hydra Guard (AI 九头蛇守卫) — 原有 VPN 满血加固模式（无需独享 IP）
 * - 释放 Clash 满血性能：关闭 IPv6 + DNS fake-ip + TUN mixed 栈 + tcp-concurrent + keep-alive
 * - 🤖 AI（GPT / Claude / Gemini）组自动筛选干净海外节点（排除香港/大陆/信息节点）并附带 REJECT 熔断（绝不 DIRECT）
 * - 拦截 AI QUIC (UDP 443) + MetaCubeX 每日规则集 + Anthropic 官方 IP 段 / CLI 进程兜底 / Persona KYC
 */

function main(config, profileName) {
  config["ipv6"] = false;
  // 清理默认模板里失效 IPv6 / 易超时明文 8.8.8.8，并放行 captive.apple.com 加速 Mac 开盖重连
  const prevDns = (config.dns && typeof config.dns === "object") ? config.dns : {};
  const prevFakeFilter = Array.isArray(prevDns["fake-ip-filter"]) ? prevDns["fake-ip-filter"] : [];
  const cleanFakeFilter = [...new Set([...prevFakeFilter, "*.lan", "*.local", "captive.apple.com"])];
  const prevNS = Array.isArray(prevDns.nameserver)
    ? prevDns.nameserver.filter(s => typeof s === "string" && !/^(8\\.8\\.8\\.8|1\\.1\\.1\\.1)$/.test(s.trim()) && !s.includes("::"))
    : [];
  const cleanNS = prevNS.length > 0
    ? [...new Set([...prevNS, "https://dns.alidns.com/dns-query", "https://doh.pub/dns-query"])]
    : ["https://dns.alidns.com/dns-query", "https://doh.pub/dns-query", "223.5.5.5"];
  config.dns = {
    ...prevDns,
    enable: true,
    ipv6: false,
    "enhanced-mode": "fake-ip",
    "default-nameserver": ["223.5.5.5", "119.29.29.29"],
    nameserver: cleanNS,
    "fake-ip-filter": cleanFakeFilter
  };

  config["tcp-concurrent"] = true;
  config["keep-alive-interval"] = 15;
  config["keep-alive-idle"] = 60;
  if (config.tun && typeof config.tun === "object") {
    config.tun.stack = "mixed";
  }

  const aiGroupName = "🤖 AI（GPT / Claude / Gemini）";
  const allNodes = (config.proxies || [])
    .filter(p => !/Traffic:|Expire:|剩余|到期|套餐|官网|流量|重置|过期|网址|通知|群组|频道/i.test(p.name))
    .map(p => p.name);

  // 优先挑美国 / 日本 / 新加坡 / 台湾等支持 GPT/Claude/Gemini 的节点，排除香港/大陆
  const preferred = allNodes.filter(n => /美国|USA|\\bUS\\b|🇺🇸|日本|JPN|\\bJP\\b|🇯🇵|新加坡|狮城|\\bSG\\b|🇸🇬|台湾|\\bTW\\b|🇹🇼/i.test(n) && !/香港|\\bHK\\b|🇭🇰|中国|\\bCN\\b/i.test(n));
  const fallback = allNodes.filter(n => !/香港|\\bHK\\b|🇭🇰|中国|\\bCN\\b/i.test(n));
  const aiCandidates = [...new Set([...(preferred.length > 0 ? preferred : (fallback.length > 0 ? fallback : allNodes)), "REJECT"])];

  let aiIdx = -1;
  config["proxy-groups"] = (config["proxy-groups"] || []).filter(g => g.name !== "🤖 AI · 前置中继（连IPRoyal）");
  for (let i = 0; i < config["proxy-groups"].length; i++) {
    const group = config["proxy-groups"][i];
    if (group.name === "OpenAI" || group.name === aiGroupName) {
      group.name = aiGroupName;
      group.proxies = aiCandidates;
      aiIdx = i;
    }
    if (Array.isArray(group.proxies)) {
      group.proxies = group.proxies.map(p => (p === "OpenAI" ? aiGroupName : p));
    }
  }

  if (aiIdx === -1) {
    config["proxy-groups"].unshift({
      name: aiGroupName,
      type: "select",
      proxies: aiCandidates
    });
  }

  config["rule-providers"] = {
    ...(config["rule-providers"] || {}),
    ai_openai: {
      type: "http", behavior: "domain", format: "mrs",
      url: "https://raw.githubusercontent.com/MetaCubeX/meta-rules-dat/meta/geo/geosite/openai.mrs",
      path: "./ruleset/ai_openai.mrs", interval: 86400
    },
    ai_anthropic: {
      type: "http", behavior: "domain", format: "mrs",
      url: "https://raw.githubusercontent.com/MetaCubeX/meta-rules-dat/meta/geo/geosite/anthropic.mrs",
      path: "./ruleset/ai_anthropic.mrs", interval: 86400
    },
    ai_gemini: {
      type: "http", behavior: "domain", format: "mrs",
      url: "https://raw.githubusercontent.com/MetaCubeX/meta-rules-dat/meta/geo/geosite/google-gemini.mrs",
      path: "./ruleset/ai_gemini.mrs", interval: 86400
    }
  };

  const localGuardRules = [
    "DOMAIN-SUFFIX,local,DIRECT",
    "IP-CIDR,127.0.0.0/8,DIRECT,no-resolve",
    "IP-CIDR,192.168.0.0/16,DIRECT,no-resolve",
    "IP-CIDR,10.0.0.0/8,DIRECT,no-resolve",
    "IP-CIDR,172.16.0.0/12,DIRECT,no-resolve",
    "IP-CIDR6,::1/128,DIRECT,no-resolve"
  ];

  const aiRules = [
    // 封堵 Apple iCloud 私密中转，防止 Safari 绕过 Clash 代理泄露出口
    "DOMAIN,mask.icloud.com,REJECT",
    "DOMAIN,mask-h2.icloud.com,REJECT",
    // 精准按进程阻断浏览器 / 指纹浏览器 / AI 客户端的 WebRTC STUN (UDP 3478 / 19302)，完全放行微信/飞书/腾讯会议/Zoom
    "AND,((NETWORK,UDP),(DST-PORT,3478),(PROCESS-NAME-REGEX,(?i)(Chrome|WebKit|Safari|Firefox|Edge|Arc|Brave|Roxy|AdsPower|BitBrowser|HubStudio|Claude|ChatGPT|Gemini|Codex))),REJECT",
    "AND,((NETWORK,UDP),(DST-PORT,19302),(PROCESS-NAME-REGEX,(?i)(Chrome|WebKit|Safari|Firefox|Edge|Arc|Brave|Roxy|AdsPower|BitBrowser|HubStudio|Claude|ChatGPT|Gemini|Codex))),REJECT",
    "AND,((NETWORK,UDP),(DST-PORT,443),(RULE-SET,ai_openai)),REJECT",
    "AND,((NETWORK,UDP),(DST-PORT,443),(RULE-SET,ai_anthropic)),REJECT",
    "AND,((NETWORK,UDP),(DST-PORT,443),(RULE-SET,ai_gemini)),REJECT",
    `RULE-SET,ai_openai,${aiGroupName}`,
    `RULE-SET,ai_anthropic,${aiGroupName}`,
    `RULE-SET,ai_gemini,${aiGroupName}`,
    `DOMAIN,openai-api.arkoselabs.com,${aiGroupName}`,
    `DOMAIN-SUFFIX,client-api.arkoselabs.com,${aiGroupName}`,
    `DOMAIN-SUFFIX,daily-cloudcode-pa.sandbox.googleapis.com,${aiGroupName}`,
    `DOMAIN-SUFFIX,autopush-cloudcode-pa.sandbox.googleapis.com,${aiGroupName}`,
    `DOMAIN-SUFFIX,withpersona.com,${aiGroupName}`,
    `DOMAIN-SUFFIX,persona.com,${aiGroupName}`,
    `IP-CIDR,160.79.104.0/23,${aiGroupName},no-resolve`,
    `IP-CIDR,153.61.224.0/22,${aiGroupName},no-resolve`,
    `IP-CIDR6,2607:6bc0::/48,${aiGroupName},no-resolve`,
    `PROCESS-NAME,ChatGPT,${aiGroupName}`,
    `PROCESS-NAME,Claude,${aiGroupName}`,
    `PROCESS-NAME,Claude Helper,${aiGroupName}`,
    `PROCESS-NAME,claude,${aiGroupName}`,
    `PROCESS-NAME,claude.exe,${aiGroupName}`,
    `PROCESS-NAME,Codex,${aiGroupName}`,
    `PROCESS-NAME,Codex (Aperitif),${aiGroupName}`,
    `PROCESS-NAME,codex,${aiGroupName}`,
    `PROCESS-NAME,Gemini,${aiGroupName}`
  ];

  const existingRules = (config.rules || []).map(r =>
    r.replace(/,OpenAI(,|$)/, `,${aiGroupName}$1`)
  );
  const topRules = [...localGuardRules, ...aiRules];
  const topRuleSet = new Set(topRules);
  config.rules = [...topRules, ...existingRules.filter(r => !topRuleSet.has(r))];

  return config;
}
"""
    }

    static func dedicatedNodeName(for countryCode: String) -> String {
        switch countryCode.uppercased() {
        case "", "US": return "🇺🇸 美国静态住宅 · IPRoyal"
        case "JP": return "🇯🇵 日本静态住宅 · 独享"
        case "GB", "UK": return "🇬🇧 英国静态住宅 · 独享"
        case "DE": return "🇩🇪 德国静态住宅 · 独享"
        case "SG": return "🇸🇬 新加坡静态住宅 · 独享"
        case "CA": return "🇨🇦 加拿大静态住宅 · 独享"
        case "AU": return "🇦🇺 澳大利亚静态住宅 · 独享"
        case "TW": return "🇹🇼 台湾静态住宅 · 独享"
        case "KR": return "🇰🇷 韩国静态住宅 · 独享"
        case "FR": return "🇫🇷 法国静态住宅 · 独享"
        case "NL": return "🇳🇱 荷兰静态住宅 · 独享"
        default: return "🌐 \(countryCode.uppercased()) 静态住宅 · 独享"
        }
    }

    static func generateScriptJS(server: String, port: Int, username: String, password: String, countryCode: String = "US") -> String {
        let escServer = jsEscape(server)
        let escUser = jsEscape(username)
        let escPass = jsEscape(password)
        let exitNodeName = jsEscape(dedicatedNodeName(for: countryCode))
        return """
/**
 * Generated by AI Hydra Guard (AI 九头蛇守卫)
 * - 独享海外静态住宅链式代理（支持美/日/英/德/新等合规地区；🤖 AI 组严格仅保留 [静态住宅, REJECT]，绝不直连）
 * - 自动订阅 MetaCubeX 官方每日更新的 OpenAI / Anthropic / Google Gemini(含Antigravity) 规则集
 * - 关闭 IPv6 + TUN mixed 栈 + tcp-concurrent + keep-alive + AI QUIC(UDP 443) 快速回落
 */

function main(config, profileName) {
  // 1. 关闭 IPv6 + 强制 DNS fake-ip（防止双栈 Wi-Fi / 5G 热点旁路与 DNS 泄露）
  config["ipv6"] = false;
  // 清理默认模板里失效 IPv6 / 易超时明文 8.8.8.8，并放行 captive.apple.com 加速 Mac 开盖重连
  const prevDns = (config.dns && typeof config.dns === "object") ? config.dns : {};
  const prevFakeFilter = Array.isArray(prevDns["fake-ip-filter"]) ? prevDns["fake-ip-filter"] : [];
  const cleanFakeFilter = [...new Set([...prevFakeFilter, "*.lan", "*.local", "captive.apple.com"])];
  const prevNS = Array.isArray(prevDns.nameserver)
    ? prevDns.nameserver.filter(s => typeof s === "string" && !/^(8\\.8\\.8\\.8|1\\.1\\.1\\.1)$/.test(s.trim()) && !s.includes("::"))
    : [];
  const cleanNS = prevNS.length > 0
    ? [...new Set([...prevNS, "https://dns.alidns.com/dns-query", "https://doh.pub/dns-query"])]
    : ["https://dns.alidns.com/dns-query", "https://doh.pub/dns-query", "223.5.5.5"];
  config.dns = {
    ...prevDns,
    enable: true,
    ipv6: false,
    "enhanced-mode": "fake-ip",
    "default-nameserver": ["223.5.5.5", "119.29.29.29"],
    nameserver: cleanNS,
    "fake-ip-filter": cleanFakeFilter
  };

  // 2. Mac 满血性能调优（内核态 mixed 栈 + 并发竞速 + 长连接保活）
  config["tcp-concurrent"] = true;
  config["keep-alive-interval"] = 15;
  config["keep-alive-idle"] = 60;
  if (config.tun && typeof config.tun === "object") {
    config.tun.stack = "mixed";
  }

  const aiGroupName = "🤖 AI（GPT / Claude / Gemini）";
  const relayGroupName = "🤖 AI · 前置中继（连IPRoyal）";

  const usExit = {
    "name": "\(exitNodeName)",
    "type": "socks5",
    "server": "\(escServer)",
    "port": \(port),
    "username": "\(escUser)",
    "password": "\(escPass)",
    "udp": true,
    "dialer-proxy": relayGroupName
  };

  const baseUpstreams = (config.proxies || [])
    .filter(p => p.name !== usExit.name && !/Traffic:|Expire:|剩余|到期|套餐|官网|流量|重置|过期|网址|通知|群组|频道/i.test(p.name))
    .map(p => p.name);

  // 自动锁定 1 个美国主前置 + 1 个日本备用前置（无美/日节点时自动取前 2 个兜底）
  const usNodes = baseUpstreams.filter(n => /美国|USA|\\bUS\\b|🇺🇸/i.test(n));
  const jpNodes = baseUpstreams.filter(n => /日本|JPN|\\bJP\\b|🇯🇵/i.test(n));
  const picked = [...usNodes.slice(0, 1), ...jpNodes.slice(0, 1)];
  const usUpstreams = picked.length > 0 ? [...new Set(picked)] : baseUpstreams.slice(0, 2);

  config.proxies = [
    ...(config.proxies || []).filter(p => p.name !== usExit.name),
    usExit
  ];

  const oldRelays = new Set(["美国住宅前置中继", "菲律宾前置中继", relayGroupName]);
  config["proxy-groups"] = (config["proxy-groups"] || []).filter(g => !oldRelays.has(g.name));

  let aiIdx = -1;
  for (let i = 0; i < config["proxy-groups"].length; i++) {
    const group = config["proxy-groups"][i];
    if (group.name === "OpenAI" || group.name === aiGroupName) {
      group.name = aiGroupName;
      group.proxies = [usExit.name, "REJECT"];
      aiIdx = i;
    } else if (group.name === "Proxies") {
      group.proxies = [...new Set([...(group.proxies || []), usExit.name])];
    }
    if (Array.isArray(group.proxies)) {
      group.proxies = group.proxies.map(p => (p === "OpenAI" ? aiGroupName : p));
    }
  }

  if (aiIdx === -1) {
    config["proxy-groups"].unshift({
      name: aiGroupName,
      type: "select",
      proxies: [usExit.name, "REJECT"]
    });
    aiIdx = 0;
  }

  config["proxy-groups"].splice(aiIdx + 1, 0, {
    name: relayGroupName,
    type: "select",
    proxies: usUpstreams
  });

  // MetaCubeX 官方每日自动更新 .mrs 二进制规则集
  config["rule-providers"] = {
    ...(config["rule-providers"] || {}),
    ai_openai: {
      type: "http",
      behavior: "domain",
      format: "mrs",
      url: "https://raw.githubusercontent.com/MetaCubeX/meta-rules-dat/meta/geo/geosite/openai.mrs",
      path: "./ruleset/ai_openai.mrs",
      interval: 86400
    },
    ai_anthropic: {
      type: "http",
      behavior: "domain",
      format: "mrs",
      url: "https://raw.githubusercontent.com/MetaCubeX/meta-rules-dat/meta/geo/geosite/anthropic.mrs",
      path: "./ruleset/ai_anthropic.mrs",
      interval: 86400
    },
    ai_gemini: {
      type: "http",
      behavior: "domain",
      format: "mrs",
      url: "https://raw.githubusercontent.com/MetaCubeX/meta-rules-dat/meta/geo/geosite/google-gemini.mrs",
      path: "./ruleset/ai_gemini.mrs",
      interval: 86400
    }
  };

  const localGuardRules = [
    "DOMAIN-SUFFIX,local,DIRECT",
    "IP-CIDR,127.0.0.0/8,DIRECT,no-resolve",
    "IP-CIDR,192.168.0.0/16,DIRECT,no-resolve",
    "IP-CIDR,10.0.0.0/8,DIRECT,no-resolve",
    "IP-CIDR,172.16.0.0/12,DIRECT,no-resolve",
    "IP-CIDR6,::1/128,DIRECT,no-resolve"
  ];

  const aiRules = [
    // 封堵 Apple iCloud 私密中转，防止 Safari 绕过 Clash 代理泄露出口
    "DOMAIN,mask.icloud.com,REJECT",
    "DOMAIN,mask-h2.icloud.com,REJECT",
    // 精准按进程阻断浏览器 / 指纹浏览器 / AI 客户端的 WebRTC STUN (UDP 3478 / 19302)，完全放行微信/飞书/腾讯会议/Zoom
    "AND,((NETWORK,UDP),(DST-PORT,3478),(PROCESS-NAME-REGEX,(?i)(Chrome|WebKit|Safari|Firefox|Edge|Arc|Brave|Roxy|AdsPower|BitBrowser|HubStudio|Claude|ChatGPT|Gemini|Codex))),REJECT",
    "AND,((NETWORK,UDP),(DST-PORT,19302),(PROCESS-NAME-REGEX,(?i)(Chrome|WebKit|Safari|Firefox|Edge|Arc|Brave|Roxy|AdsPower|BitBrowser|HubStudio|Claude|ChatGPT|Gemini|Codex))),REJECT",
    // 拦截 AI 域名 QUIC (UDP 443)，1ms 自动回落稳定 TCP HTTP/2
    "AND,((NETWORK,UDP),(DST-PORT,443),(RULE-SET,ai_openai)),REJECT",
    "AND,((NETWORK,UDP),(DST-PORT,443),(RULE-SET,ai_anthropic)),REJECT",
    "AND,((NETWORK,UDP),(DST-PORT,443),(RULE-SET,ai_gemini)),REJECT",
    `RULE-SET,ai_openai,${aiGroupName}`,
    `RULE-SET,ai_anthropic,${aiGroupName}`,
    `RULE-SET,ai_gemini,${aiGroupName}`,
    `DOMAIN,openai-api.arkoselabs.com,${aiGroupName}`,
    `DOMAIN-SUFFIX,client-api.arkoselabs.com,${aiGroupName}`,
    `DOMAIN-SUFFIX,daily-cloudcode-pa.sandbox.googleapis.com,${aiGroupName}`,
    `DOMAIN-SUFFIX,autopush-cloudcode-pa.sandbox.googleapis.com,${aiGroupName}`,
    `DOMAIN-SUFFIX,withpersona.com,${aiGroupName}`,
    `DOMAIN-SUFFIX,persona.com,${aiGroupName}`,
    `IP-CIDR,160.79.104.0/23,${aiGroupName},no-resolve`,
    `IP-CIDR,153.61.224.0/22,${aiGroupName},no-resolve`,
    `IP-CIDR6,2607:6bc0::/48,${aiGroupName},no-resolve`,
    `PROCESS-NAME,ChatGPT,${aiGroupName}`,
    `PROCESS-NAME,Claude,${aiGroupName}`,
    `PROCESS-NAME,Claude Helper,${aiGroupName}`,
    `PROCESS-NAME,claude,${aiGroupName}`,
    `PROCESS-NAME,claude.exe,${aiGroupName}`,
    `PROCESS-NAME,Codex,${aiGroupName}`,
    `PROCESS-NAME,Codex (Aperitif),${aiGroupName}`,
    `PROCESS-NAME,codex,${aiGroupName}`,
    `PROCESS-NAME,Gemini,${aiGroupName}`
  ];

  const existingRules = (config.rules || []).map(r =>
    r.replace(/,OpenAI(,|$)/, `,${aiGroupName}$1`)
  );
  const topRules = [...localGuardRules, ...aiRules];
  const topRuleSet = new Set(topRules);
  config.rules = [...topRules, ...existingRules.filter(r => !topRuleSet.has(r))];

  return config;
}
"""
    }

    static func applyClaudeGuard(config: ISPConfig) -> Result<String, Error> {
        let fm = FileManager.default
        let rawPort = config.clashPort.trimmingCharacters(in: .whitespaces)
        let cPort = (Int(rawPort).map { (1...65535).contains($0) } == true) ? rawPort : "7897"
        let rawTZ = config.timezone.trimmingCharacters(in: .whitespaces)
        let tz = regexMatch(#"^[A-Za-z0-9_/\-+]+$"#, in: rawTZ) ? rawTZ : "America/Los_Angeles"
        let realBin = config.realClaudePath.trimmingCharacters(in: .whitespaces)
        guard !realBin.isEmpty && realBin != wrapperPath && !realBin.contains("\"") && !realBin.contains("\n") else {
            return .failure(NSError(domain: "AIHydraGuard", code: 30, userInfo: [NSLocalizedDescriptionKey: "真实 claude 二进制路径无效（不能指向包装脚本自身）"]))
        }
        guard fm.isExecutableFile(atPath: realBin) else {
            return .success("本机未安装 Claude Code CLI，已跳过命令行保护壳（仅用网页版无需配置）")
        }
        _ = createBackup()

        do {
            // 1. Write ~/.local/bin/claude wrapper (unlock uchg first if locked)
            let localBin = "\(homeDir)/.local/bin"
            try fm.createDirectory(atPath: localBin, withIntermediateDirectories: true)
            if fm.fileExists(atPath: wrapperPath) {
                _ = run("/usr/bin/chflags", ["nouchg", wrapperPath])
                _ = run("/bin/chmod", ["644", wrapperPath])
            }
            let script = """
#!/bin/sh
# Hard kill-switch by AI Hydra Guard: refuse to launch if Clash (127.0.0.1:\(cPort)) is not listening
if ! /usr/bin/nc -z -G 1 127.0.0.1 \(cPort) >/dev/null 2>&1; then
  echo "ERROR: Clash Verge (127.0.0.1:\(cPort)) is not running. Aborting claude to prevent direct IP leak." >&2
  exit 1
fi

export TZ="\(tz)"
export LANG="en_US.UTF-8"
export LC_ALL="en_US.UTF-8"
export BROWSER="false"
export HTTP_PROXY="http://127.0.0.1:\(cPort)"
export HTTPS_PROXY="http://127.0.0.1:\(cPort)"
export ALL_PROXY="http://127.0.0.1:\(cPort)"
export http_proxy="http://127.0.0.1:\(cPort)"
export https_proxy="http://127.0.0.1:\(cPort)"
export all_proxy="http://127.0.0.1:\(cPort)"
export NO_PROXY="localhost,127.0.0.1,::1,.local"
export no_proxy="localhost,127.0.0.1,::1,.local"

exec "\(realBin)" "$@"
"""
            try script.write(toFile: wrapperPath, atomically: true, encoding: .utf8)
            _ = run("/bin/chmod", ["555", wrapperPath])
            _ = run("/usr/bin/chflags", ["uchg", wrapperPath])

            // 2. Merge env into ~/.claude/settings.json without touching MCP/skills/hooks
            let claudeDir = "\(homeDir)/.claude"
            try fm.createDirectory(atPath: claudeDir, withIntermediateDirectories: true)
            var rootObj: [String: Any] = [:]
            if let data = fm.contents(atPath: settingsJsonPath),
               let parsed = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                rootObj = parsed
            }
            var envObj = (rootObj["env"] as? [String: Any]) ?? [:]
            envObj["TZ"] = tz
            envObj["LANG"] = "en_US.UTF-8"
            envObj["LC_ALL"] = "en_US.UTF-8"
            envObj["HTTP_PROXY"] = "http://127.0.0.1:\(cPort)"
            envObj["HTTPS_PROXY"] = "http://127.0.0.1:\(cPort)"
            envObj["ALL_PROXY"] = "http://127.0.0.1:\(cPort)"
            envObj["NO_PROXY"] = "localhost,127.0.0.1,::1,.local"
            envObj.removeValue(forKey: "ANTHROPIC_BASE_URL")
            envObj.removeValue(forKey: "ANTHROPIC_AUTH_TOKEN")
            envObj.removeValue(forKey: "DISABLE_TELEMETRY")
            envObj.removeValue(forKey: "DISABLE_ERROR_REPORTING")
            rootObj["env"] = envObj

            let outData = try JSONSerialization.data(withJSONObject: rootObj, options: [.prettyPrinted, .sortedKeys])
            try outData.write(to: URL(fileURLWithPath: settingsJsonPath), options: .atomic)

            // 3. Ensure ~/.local/bin is prioritized in ~/.zshrc, ~/.zprofile and ~/.zshenv (covers non-interactive zsh -c)
            let pathLine = "export PATH=\"$HOME/.local/bin:$PATH\""
            for rc in ["\(homeDir)/.zshrc", "\(homeDir)/.zprofile", "\(homeDir)/.zshenv"] {
                let existing = (try? String(contentsOfFile: rc, encoding: .utf8)) ?? ""
                let tailLines = existing.components(separatedBy: .newlines).suffix(5).joined(separator: "\n")
                if !tailLines.contains(".local/bin:$PATH") {
                    let appended = existing + (existing.hasSuffix("\n") || existing.isEmpty ? "" : "\n") + "\n# Added by AI Hydra Guard\n\(pathLine)\n"
                    try appended.write(toFile: rc, atomically: true, encoding: .utf8)
                }
            }

            return .success("已部署双层硬熔断（~/.local/bin/claude 已加 uchg 锁 + settings.json 已合并）")
        } catch {
            return .failure(error)
        }
    }

    static func syncMetaCubeX(clashPort: String) -> Result<String, Error> {
        let fm = FileManager.default
        try? fm.createDirectory(atPath: rulesetDir, withIntermediateDirectories: true)
        var notes: [String] = []
        var anyUpdated = false
        for src in metaCubeXSources {
            var args = ["-fsSL", "--max-time", "12"]
            if isPortOpen("127.0.0.1", port: clashPort) {
                args += ["-x", "http://127.0.0.1:\(clashPort)"]
            }
            args.append(src.url)
            let tmpPath = "\(rulesetDir)/.\(src.filename).tmp"
            args += ["-o", tmpPath]
            let r = run("/usr/bin/curl", args, timeout: 15)
            guard r.code == 0, let remoteData = fm.contents(atPath: tmpPath), !remoteData.isEmpty else {
                try? fm.removeItem(atPath: tmpPath)
                return .failure(NSError(domain: "AIHydraGuard", code: 40, userInfo: [NSLocalizedDescriptionKey: "拉取 \(src.filename) 失败，请检查 Clash 连通性"]))
            }
            let dst = "\(rulesetDir)/\(src.filename)"
            let localData = fm.contents(atPath: dst)
            if localData != remoteData {
                try? fm.removeItem(atPath: dst)
                try? fm.moveItem(atPath: tmpPath, toPath: dst)
                anyUpdated = true
                notes.append("\(src.filename):已更新(\(remoteData.count)B)")
            } else {
                try? fm.removeItem(atPath: tmpPath)
                notes.append("\(src.filename):已是最新(\(remoteData.count)B)")
            }
        }
        return .success(notes.joined(separator: " · ") + (anyUpdated ? "（建议重载 Clash 生效）" : ""))
    }

    static func disableWifiIPv6(service: String) -> Result<String, Error> {
        let r = run("/usr/sbin/networksetup", ["-setv6off", service], timeout: 8)
        if r.code == 0 {
            return .success("已关闭 \(service) 的 IPv6")
        }
        // Fallback: native macOS admin privilege prompt via osascript (safe shell + AppleScript escaping)
        let shellSafe = service.replacingOccurrences(of: "'", with: "'\\''")
        let appleScriptSafe = shellSafe
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let osa = run("/usr/bin/osascript", ["-e", "do shell script \"/usr/sbin/networksetup -setv6off '\(appleScriptSafe)'\" with administrator privileges"], timeout: 30)
        if osa.code == 0 {
            return .success("已通过管理员授权关闭 \(service) 的 IPv6")
        }
        return .failure(NSError(domain: "AIHydraGuard", code: 50, userInfo: [NSLocalizedDescriptionKey: osa.stderr.isEmpty ? "关闭 IPv6 被取消或失败" : osa.stderr]))
    }

    static func reloadClashVerge(clashPort: String) -> Result<String, Error> {
        // 1. Try graceful AppleScript quit first
        _ = run("/usr/bin/osascript", ["-e", "tell application \"Clash Verge\" to quit"], timeout: 4)
        for _ in 0..<8 {
            if run("/usr/bin/pgrep", ["-x", "clash-verge"]).stdout.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { break }
            Thread.sleep(forTimeInterval: 0.2)
        }
        // 2. Fallback if macOS TCC Automation permission blocked AppleEvents: clean SIGTERM (no TCC needed)
        if !run("/usr/bin/pgrep", ["-x", "clash-verge"]).stdout.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            _ = run("/usr/bin/pkill", ["-TERM", "-x", "clash-verge"], timeout: 4)
            for _ in 0..<15 {
                if run("/usr/bin/pgrep", ["-x", "clash-verge"]).stdout.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { break }
                Thread.sleep(forTimeInterval: 0.25)
            }
        }
        _ = run("/usr/bin/open", ["-g", "-a", "Clash Verge"], timeout: 6)
        for _ in 0..<25 {
            if isPortOpen("127.0.0.1", port: clashPort) { break }
            Thread.sleep(forTimeInterval: 0.35)
        }
        Thread.sleep(forTimeInterval: 1.0)
        return isPortOpen("127.0.0.1", port: clashPort)
            ? .success("Clash Verge Rev 已重载并恢复端口 \(clashPort)")
            : .failure(NSError(domain: "AIHydraGuard", code: 60, userInfo: [NSLocalizedDescriptionKey: "Clash Verge Rev 重载后端口 \(clashPort) 未就绪，请手动查看 Clash 界面"]))
    }

    /// Detects the live active Clash VPN node name + type via Mihomo runtime `/proxies`
    /// and runs the exact same multi-source purity/fraud inspection on its current exit IP.
    static func fetchCurrentVPNNodeReport(clashPort: String, forceRefresh: Bool = false) -> Result<VPNNodeSnapshot, Error> {
        let portAlive = isPortOpen("127.0.0.1", port: clashPort)
        guard portAlive else {
            return .failure(NSError(domain: "AIHydraGuard", code: 80, userInfo: [
                NSLocalizedDescriptionKey: "Clash 代理端口 \(clashPort) 未运行，无法获取当前 VPN 节点"
            ]))
        }

        // 1. Read live active node name + protocol from Mihomo /proxies
        var activeNode = "当前代理出口"
        var activeType = ""
        var aiGroupNode = ""
        if let ctl = findMihomoController() {
            var args = ["-sS", "--max-time", "3"]
            let url: String
            if let sock = ctl.unixSocket {
                args += ["--unix-socket", sock]
                url = "http://localhost/proxies"
            } else if let tcp = ctl.tcpAddress {
                if let sec = ctl.secret, !sec.isEmpty {
                    args += ["-H", "Authorization: Bearer \(sec)"]
                }
                url = "http://\(tcp)/proxies"
            } else {
                url = ""
            }
            if !url.isEmpty {
                args.append(url)
                let r = run("/usr/bin/curl", args, timeout: 4)
                if r.code == 0, let data = r.stdout.data(using: .utf8),
                   let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let proxies = root["proxies"] as? [String: [String: Any]] {

                    func resolveLeaf(_ groupName: String) -> (String, String)? {
                        guard let grp = proxies[groupName], var cur = grp["now"] as? String, !cur.isEmpty else { return nil }
                        var visited: Set<String> = [groupName]
                        while let nextObj = proxies[cur], let nextNow = nextObj["now"] as? String, !nextNow.isEmpty, !visited.contains(nextNow) {
                            visited.insert(cur)
                            cur = nextNow
                        }
                        let t = (proxies[cur]?["type"] as? String) ?? ""
                        return (cur, t)
                    }

                    let preferredGroups = [
                        "Proxies", "Proxy", "PROXY", "🚀 节点选择", "🔰 节点选择",
                        "节点选择", "选择节点", "Final", "🐟 漏网之鱼", "GLOBAL"
                    ]
                    for g in preferredGroups {
                        if let resolved = resolveLeaf(g), resolved.0 != "DIRECT" && resolved.0 != "REJECT" {
                            activeNode = resolved.0
                            activeType = resolved.1
                            break
                        }
                    }
                    if let aiRes = resolveLeaf("🤖 AI（GPT / Claude / Gemini）") {
                        aiGroupNode = aiRes.0
                    }
                }
            }
        }

        // 2. Discover actual current daily VPN exit IP via Cloudflare trace (fallback: ip-api)
        var exitIP = traceEndpoint("https://www.cloudflare.com/cdn-cgi/trace", clashPort: clashPort)["ip"] ?? ""
        if exitIP.isEmpty {
            let r = run("/usr/bin/curl", ["-sS", "--max-time", "6", "-x", "http://127.0.0.1:\(clashPort)", "http://ip-api.com/json/?fields=query"], timeout: 8)
            if r.code == 0, let d = r.stdout.data(using: .utf8),
               let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
               let q = j["query"] as? String {
                exitIP = q
            }
        }
        guard !exitIP.isEmpty else {
            return .failure(NSError(domain: "AIHydraGuard", code: 81, userInfo: [
                NSLocalizedDescriptionKey: "无法探测当前 VPN 出口 IP，请检查 Clash 节点是否连通"
            ]))
        }

        // 3. Run the exact same 3-source parallel purity check on this live VPN exit IP
        switch fetchIPPurityReport(exitIP, clashPort: clashPort, forceRefresh: forceRefresh) {
        case .success(let rep):
            return .success(VPNNodeSnapshot(nodeName: activeNode, nodeType: activeType, aiGroupNode: aiGroupNode, report: rep))
        case .failure(let err):
            return .failure(err)
        }
    }

    static func openClashVerge() {
        _ = run("/usr/bin/open", ["-a", "Clash Verge"], timeout: 5)
    }

    static func openInternetSharingSettings() {
        _ = run("/usr/bin/open", ["x-apple.systempreferences:com.apple.Sharing-Settings.extension?Internet"], timeout: 5)
    }

    // MARK: - Runtime-Only Phone KYC Same-IP Share (Zero Config File Mutation!)
    struct MihomoController: Sendable {
        let unixSocket: String?
        let tcpAddress: String?
        let secret: String?
    }

    static func findMihomoController() -> MihomoController? {
        let fm = FileManager.default
        let uid = getuid()

        // 1. Clash Verge Rev system-service unix socket (most common on macOS)
        let svcSock = "/var/run/clash-verge-service/users/\(uid)/verge-mihomo.sock"
        if fm.fileExists(atPath: svcSock) {
            return MihomoController(unixSocket: svcSock, tcpAddress: nil, secret: nil)
        }

        // 2. Dynamically inspect running verge-mihomo process -ext-ctl-unix argument
        let psOut = run("/usr/bin/pgrep", ["-fl", "verge-mihomo"], timeout: 3).stdout
        if let dynSock = firstCapture(#"-ext-ctl-unix\s+(\S+)"#, in: psOut), fm.fileExists(atPath: dynSock) {
            return MihomoController(unixSocket: dynSock, tcpAddress: nil, secret: nil)
        }

        // 3. Fallback to config.yaml external-controller-unix or TCP external-controller
        if let cfgTxt = try? String(contentsOfFile: clashConfigPath, encoding: .utf8) {
            if let cfgSock = firstCapture(#"(?m)^external-controller-unix:\s*(.+)$"#, in: cfgTxt)?
                .trimmingCharacters(in: CharacterSet(charactersIn: " '\"")),
               fm.fileExists(atPath: cfgSock) {
                return MihomoController(unixSocket: cfgSock, tcpAddress: nil, secret: nil)
            }
            if let tcp = firstCapture(#"(?m)^external-controller:\s*(.+)$"#, in: cfgTxt)?
                .trimmingCharacters(in: CharacterSet(charactersIn: " '\"")),
               !tcp.isEmpty {
                let sec = firstCapture(#"(?m)^secret:\s*(.+)$"#, in: cfgTxt)?
                    .trimmingCharacters(in: CharacterSet(charactersIn: " '\""))
                return MihomoController(unixSocket: nil, tcpAddress: tcp, secret: sec)
            }
        }
        return nil
    }

    /// Verifies live macOS system DNS actually resolves AI domains into Clash TUN fake-ip range (198.18.0.0/15)
    static func probeFakeIPDNS() -> (isFakeIP: Bool, resolvedIP: String) {
        let r = run("/usr/bin/dscacheutil", ["-q", "host", "-a", "name", "openai.com"], timeout: 3)
        if let ip = firstCapture(#"(?m)^ip_address:\s*(\d+\.\d+\.\d+\.\d+)"#, in: r.stdout) {
            let isFake = ip.hasPrefix("198.18.") || ip.hasPrefix("198.19.")
            return (isFake, ip)
        }
        return (false, "")
    }

    static func getLiveClashRuntime() -> (allowLan: Bool, mode: String)? {
        guard let ctl = findMihomoController() else { return nil }
        var args = ["-sS", "--max-time", "3"]
        let url: String
        if let sock = ctl.unixSocket {
            args += ["--unix-socket", sock]
            url = "http://localhost/configs"
        } else if let tcp = ctl.tcpAddress {
            if let sec = ctl.secret, !sec.isEmpty {
                args += ["-H", "Authorization: Bearer \(sec)"]
            }
            url = "http://\(tcp)/configs"
        } else {
            return nil
        }
        args.append(url)
        let r = run("/usr/bin/curl", args, timeout: 4)
        guard r.code == 0, let data = r.stdout.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let allowLan = obj["allow-lan"] as? Bool else {
            return nil
        }
        let mode = (obj["mode"] as? String) ?? ""
        return (allowLan, mode)
    }

    static func getLiveAllowLan() -> Bool? {
        getLiveClashRuntime()?.allowLan
    }

    /// Toggles ONLY Clash in-memory `allow-lan` via Mihomo runtime API.
    /// Never writes or modifies Script.js, config.yaml, or verge.yaml — 100% fail-safe!
    static func setTemporaryKYCShare(enabled: Bool) -> Result<String, Error> {
        guard let ctl = findMihomoController() else {
            return .failure(NSError(domain: "AIHydraGuard", code: 70, userInfo: [
                NSLocalizedDescriptionKey: "未找到运行中的 Clash 内核控制通道，请确认 Clash Verge Rev 已启动"
            ]))
        }
        var args = ["-sS", "--max-time", "4", "-X", "PATCH", "-H", "Content-Type: application/json",
                    "-d", enabled ? #"{"allow-lan":true}"# : #"{"allow-lan":false}"#]
        let url: String
        if let sock = ctl.unixSocket {
            args += ["--unix-socket", sock]
            url = "http://localhost/configs"
        } else if let tcp = ctl.tcpAddress {
            if let sec = ctl.secret, !sec.isEmpty {
                args += ["-H", "Authorization: Bearer \(sec)"]
            }
            url = "http://\(tcp)/configs"
        } else {
            return .failure(NSError(domain: "AIHydraGuard", code: 71, userInfo: [
                NSLocalizedDescriptionKey: "Clash 控制通道不可用"
            ]))
        }
        args.append(url)
        let r = run("/usr/bin/curl", args, timeout: 5)
        guard r.code == 0 else {
            return .failure(NSError(domain: "AIHydraGuard", code: 72, userInfo: [
                NSLocalizedDescriptionKey: "切换 Clash 局域网共享失败：\(r.stderr)"
            ]))
        }
        let verified = getLiveAllowLan()
        if verified == enabled {
            return .success(enabled
                ? "已临时开启手机同 IP 共享（仅内存生效，未改任何配置文件，重启 Clash 也会自动关）"
                : "已关闭临时手机共享并还原为安全状态（allow-lan=false）")
        }
        return .failure(NSError(domain: "AIHydraGuard", code: 73, userInfo: [
            NSLocalizedDescriptionKey: "已发送切换指令但校验未生效，请检查 Clash Verge 状态"
        ]))
    }

    /// Returns Mac's Wi-Fi LAN IP and (if macOS Internet Sharing hotspot is active) hotspot gateway IP
    static func detectMacLanIPs() -> (wifiIP: String?, hotspotIP: String?) {
        var wifiIP: String? = nil
        for iface in ["en0", "en1", "en2"] {
            let r = run("/usr/sbin/ipconfig", ["getifaddr", iface], timeout: 2)
            let ip = r.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
            if r.code == 0 && !ip.isEmpty {
                wifiIP = ip
                break
            }
        }
        var hotspotIP: String? = nil
        for br in ["bridge100", "bridge101"] {
            let r = run("/usr/sbin/ipconfig", ["getifaddr", br], timeout: 2)
            let ip = r.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
            if r.code == 0 && !ip.isEmpty {
                hotspotIP = ip
                break
            }
        }
        return (wifiIP, hotspotIP)
    }

    static func cleanOldKeychain() -> Result<String, Error> {
        let r = run("/usr/bin/security", ["delete-generic-password", "-s", "Claude Safe Storage"], timeout: 8)
        if r.code == 0 {
            return .success("已删除旧的 Claude Safe Storage 钥匙串条目（未动现用 CLI 登录态）")
        }
        return .success("钥匙串中已无 Claude Safe Storage 残留")
    }

    static func cleanDesktopCache() -> Result<String, Error> {
        let fm = FileManager.default
        var cleaned = 0
        let cachesDir = "\(homeDir)/Library/Caches"
        let items = ((try? fm.contentsOfDirectory(atPath: cachesDir)) ?? []).filter { $0.hasPrefix("com.anthropic.claudefordesktop") }
        for item in items {
            if (try? fm.removeItem(atPath: "\(cachesDir)/\(item)")) != nil { cleaned += 1 }
        }
        let extraFiles = [
            "\(homeDir)/Library/Application Support/Claude/ant-device-registry.json",
            "\(homeDir)/Library/Application Support/Claude/ccd-ids.json",
            "\(homeDir)/.claude/.oauth_refresh.lock"
        ]
        for f in extraFiles where fm.fileExists(atPath: f) {
            if (try? fm.removeItem(atPath: f)) != nil { cleaned += 1 }
        }
        return .success(cleaned == 0 ? "本机已干净，无需清理" : "已安全清理 \(cleaned) 项旧桌面端缓存 / 设备指纹 / 锁文件（未动现用登录态）")
    }

    // MARK: - Silent In-App GitHub Release Update Checker
    static func isVersion(_ remote: String, newerThan local: String) -> Bool {
        let rParts = remote.trimmingCharacters(in: CharacterSet(charactersIn: "vV ")).split(separator: ".").compactMap { Int($0) }
        let lParts = local.trimmingCharacters(in: CharacterSet(charactersIn: "vV ")).split(separator: ".").compactMap { Int($0) }
        let count = max(rParts.count, lParts.count)
        for i in 0..<count {
            let rv = i < rParts.count ? rParts[i] : 0
            let lv = i < lParts.count ? lParts[i] : 0
            if rv != lv { return rv > lv }
        }
        return false
    }

    enum UpdateCheckResult: Sendable {
        case available(AppUpdateInfo)
        case upToDate
        case failed
    }

    static func checkLatestGitHubRelease(clashPort: String) -> UpdateCheckResult {
        let useProxy = isPortOpen("127.0.0.1", port: clashPort)
        let proxyArgs = useProxy ? ["-x", "http://127.0.0.1:\(clashPort)"] : []
        let r = run("/usr/bin/curl", ["-fsSL", "--max-time", "6", "-H", "Accept: application/vnd.github+json"] + proxyArgs + ["https://api.github.com/repos/vihuela/macAiGuard/releases/latest"], timeout: 8)
        guard r.code == 0, let data = r.stdout.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tag = obj["tag_name"] as? String else {
            return .failed
        }
        guard isVersion(tag, newerThan: appVersion) else { return .upToDate }
        let htmlURL = (obj["html_url"] as? String) ?? "https://github.com/vihuela/macAiGuard/releases/latest"
        var dlURL = htmlURL
        if let assets = obj["assets"] as? [[String: Any]],
           let zip = assets.first(where: { (($0["name"] as? String) ?? "").hasSuffix("-macOS-universal.zip") }),
           let url = zip["browser_download_url"] as? String {
            dlURL = url
        }
        return .available(AppUpdateInfo(latestVersion: tag, releaseURL: htmlURL, downloadURL: dlURL))
    }

    // MARK: - Live AI Service Availability Probes (OpenAI 401/403, Gemini Anti-CN, Claude Trace)
    static func probeAIService(_ provider: AIProviderID, clashPort: String, expectedIP: String) -> AIProbeVerdict {
        let proxyArgs = ["-x", "http://127.0.0.1:\(clashPort)"]
        switch provider {
        case .openai:
            let r = run("/usr/bin/curl", ["-sS", "-o", "/dev/null", "-w", "%{http_code}", "--max-time", "7"] + proxyArgs + ["https://api.openai.com/v1/models"], timeout: 9)
            let code = r.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
            if code == "401" || code == "200" {
                return AIProbeVerdict(label: "API 放行", ok: true, detail: "OpenAI API 返回 HTTP \(code)，当前 IP 与地区完全放行")
            } else if code == "403" {
                return AIProbeVerdict(label: "地区/IP 被拒", ok: false, detail: "OpenAI API 返回 HTTP 403，当前节点可能被风控或地区受限")
            }
            return AIProbeVerdict(label: "连通异常", ok: false, detail: "OpenAI API 响应异常 (HTTP \(code.isEmpty ? "超时" : code))")

        case .anthropic:
            let tr = traceEndpoint("https://claude.ai/cdn-cgi/trace", clashPort: clashPort)
            let ip = tr["ip"] ?? ""
            let loc = tr["loc"] ?? ""
            let blocked: Set<String> = ["CN", "HK", "MO", "RU", ""]
            if !ip.isEmpty && !blocked.contains(loc) && (expectedIP.isEmpty || ip == expectedIP) {
                return AIProbeVerdict(label: "实测通畅 · \(loc)", ok: true, detail: "Claude 出口命中合规地区 \(loc)")
            }
            return AIProbeVerdict(label: "出口异常", ok: false, detail: loc.isEmpty ? "无法连接 claude.ai" : "Claude 出口落在异常地区 (\(loc))")

        case .gemini:
            let r = run("/usr/bin/curl", ["-sS", "-o", "/dev/null", "-w", "%{http_code}|%{redirect_url}", "--max-time", "7"] + proxyArgs + ["https://gemini.google.com/app"], timeout: 9)
            let parts = r.stdout.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: "|", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
            let code = parts.first ?? ""
            let redir = (parts.count > 1 ? parts[1] : "").lowercased()
            if redir.contains("/sorry") || redir.contains("unsupported") || redir.contains("/faq") || code == "403" || code == "451" {
                return AIProbeVerdict(label: "疑似送中/风控", ok: false, detail: "Gemini 被重定向或拒绝 (HTTP \(code))，建议更换干净节点")
            }
            if code == "200" || code == "302" || code == "301" {
                return AIProbeVerdict(label: "未送中 · 可用", ok: true, detail: "Gemini 入口正常可达 (HTTP \(code)，无 /sorry 或送中跳转)")
            }
            return AIProbeVerdict(label: "连通异常", ok: false, detail: "Gemini 响应异常 (HTTP \(code.isEmpty ? "超时" : code))")
        }
    }

    // MARK: - Regex Utilities
    static func regexMatch(_ pattern: String, in text: String) -> Bool {
        (try? NSRegularExpression(pattern: pattern))?.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil
    }

    static func firstCapture(_ pattern: String, in text: String) -> String? {
        guard let re = try? NSRegularExpression(pattern: pattern),
              let m = re.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              m.numberOfRanges > 1,
              let r = Range(m.range(at: 1), in: text) else { return nil }
        return String(text[r])
    }

    static func allCaptures(_ pattern: String, in text: String) -> [String] {
        guard let re = try? NSRegularExpression(pattern: pattern) else { return [] }
        let matches = re.matches(in: text, range: NSRange(text.startIndex..., in: text))
        return matches.compactMap { m in
            guard m.numberOfRanges > 1, let r = Range(m.range(at: 1), in: text) else { return nil }
            return String(text[r])
        }
    }

    static func jsEscape(_ s: String) -> String {
        s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
    }

    // MARK: - AI Routing Panel Data Loader & Live Domain Probe (v2.7)
    static let listCacheDir = "\(backupRoot)/ruleset-lists"

    static func builtInFallbackDomains(for provider: AIProviderID) -> [String] {
        switch provider {
        case .openai:
            return ["openai.com", "chatgpt.com", "oaistatic.com", "oaiusercontent.com", "oaistatsig.com", "chat.com", "openai.org", "sora.com"]
        case .anthropic:
            return ["claude.ai", "anthropic.com", "claude.com", "clau.de", "claude.dev", "claude.app", "ant.dev"]
        case .gemini:
            return ["gemini.google.com", "aistudio.google.com", "generativelanguage.googleapis.com", "antigravity.google", "deepmind.google", "ai.google.dev", "ai.dev", "bard.google.com"]
        }
    }

    static func parseDomainList(_ raw: String) -> [String] {
        var seen = Set<String>()
        var out: [String] = []
        for line in raw.components(separatedBy: .newlines) {
            var s = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if s.isEmpty || s.hasPrefix("#") { continue }
            if s.hasPrefix("+.") { s = String(s.dropFirst(2)) }
            else if s.hasPrefix(".") { s = String(s.dropFirst(1)) }
            s = s.lowercased()
            if !s.isEmpty && seen.insert(s).inserted {
                out.append(s)
            }
        }
        return out
    }

    static func fetchOrReadDomainList(for provider: AIProviderID, clashPort: String) -> [String] {
        let fm = FileManager.default
        try? fm.createDirectory(atPath: listCacheDir, withIntermediateDirectories: true)
        let cachePath = "\(listCacheDir)/\(provider.listFilename)"

        // Use fresh local cache (< 12h) for instant snappy load; refresh in background or if stale
        if let attr = try? fm.attributesOfItem(atPath: cachePath),
           let mod = attr[.modificationDate] as? Date,
           Date().timeIntervalSince(mod) < 43200,
           let cached = try? String(contentsOfFile: cachePath, encoding: .utf8) {
            let parsed = parseDomainList(cached)
            if !parsed.isEmpty { return parsed }
        }

        let useProxy = isPortOpen("127.0.0.1", port: clashPort)
        let proxyArgs = useProxy ? ["-x", "http://127.0.0.1:\(clashPort)"] : []
        let r = run("/usr/bin/curl", ["-fsSL", "--max-time", "7"] + proxyArgs + [provider.listURL], timeout: 9)
        if r.code == 0, !r.stdout.isEmpty {
            let parsed = parseDomainList(r.stdout)
            if !parsed.isEmpty {
                try? r.stdout.write(toFile: cachePath, atomically: true, encoding: .utf8)
                return parsed
            }
        }

        if let cached = try? String(contentsOfFile: cachePath, encoding: .utf8) {
            let parsed = parseDomainList(cached)
            if !parsed.isEmpty { return parsed }
        }
        return builtInFallbackDomains(for: provider)
    }

    static func fetchLiveActiveHosts() -> (hostsByChain: [(host: String, chains: [String])], totalAI: Int) {
        guard let ctl = findMihomoController() else { return ([], 0) }
        var args = ["-sS", "--max-time", "3"]
        let url: String
        if let sock = ctl.unixSocket {
            args += ["--unix-socket", sock]
            url = "http://localhost/connections"
        } else if let tcp = ctl.tcpAddress {
            if let sec = ctl.secret, !sec.isEmpty { args += ["-H", "Authorization: Bearer \(sec)"] }
            url = "http://\(tcp)/connections"
        } else {
            return ([], 0)
        }
        args.append(url)
        let r = run("/usr/bin/curl", args, timeout: 4)
        guard r.code == 0, let data = r.stdout.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let conns = obj["connections"] as? [[String: Any]] else {
            return ([], 0)
        }
        var out: [(String, [String])] = []
        var aiCount = 0
        for c in conns {
            let meta = (c["metadata"] as? [String: Any]) ?? [:]
            let host = ((meta["host"] as? String) ?? "").lowercased()
            let chains = (c["chains"] as? [String]) ?? []
            if !host.isEmpty {
                out.append((host, chains))
            }
            if chains.contains(where: { $0.contains("🤖 AI") || $0.contains("静态住宅") || $0.contains("IPRoyal") }) {
                aiCount += 1
            }
        }
        return (out, aiCount)
    }

    static func hostMatchesDomain(_ host: String, domain: String) -> Bool {
        let h = host.lowercased()
        let d = domain.lowercased()
        return h == d || h.hasSuffix(".\(d)")
    }

    static func loadRoutingDashboard(config: ISPConfig) -> RoutingDashboardSnapshot {
        let cPort = config.clashPort.isEmpty ? "7897" : config.clashPort
        let clashOnline = isPortOpen("127.0.0.1", port: cPort)
        let yamlTxt = (try? String(contentsOfFile: clashYamlPath, encoding: .utf8)) ?? ""
        let scriptTxt = (try? String(contentsOfFile: scriptJsPath, encoding: .utf8)) ?? ""
        let expectedIP = firstCapture(#""server"\s*:\s*"(\d+\.\d+\.\d+\.\d+)""#, in: scriptTxt) ?? config.server
        let isDedicated = !expectedIP.isEmpty

        // Parallel fetch of the 3 MetaCubeX .list domain files + live Clash connections + live AI availability probes
        let group = DispatchGroup()
        let lock = NSLock()
        var domainMap: [AIProviderID: [String]] = [:]
        var probeMap: [AIProviderID: AIProbeVerdict] = [:]
        var activeData: (hostsByChain: [(host: String, chains: [String])], totalAI: Int) = ([], 0)

        for p in AIProviderID.allCases {
            group.enter()
            DispatchQueue.global(qos: .userInitiated).async {
                let list = fetchOrReadDomainList(for: p, clashPort: cPort)
                lock.lock()
                domainMap[p] = list
                lock.unlock()
                group.leave()
            }
            if clashOnline {
                group.enter()
                DispatchQueue.global(qos: .userInitiated).async {
                    let verdict = probeAIService(p, clashPort: cPort, expectedIP: expectedIP)
                    lock.lock()
                    probeMap[p] = verdict
                    lock.unlock()
                    group.leave()
                }
            }
        }
        group.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            let live = fetchLiveActiveHosts()
            lock.lock()
            activeData = live
            lock.unlock()
            group.leave()
        }
        group.wait()

        // Inspect live Clash groups for AI exit & daily exit
        let aiGrpBlk = firstCapture(#"(?m)^\s*-\s*name:\s*🤖 AI（GPT / Claude / Gemini）\n((?:[ \t]+.*\n)+?)(?=^\s*-\s*name:|\z)"#, in: yamlTxt) ?? ""
        let aiProxies = allCaptures(#"(?m)^\s*-\s*(.+)$"#, in: aiGrpBlk).map { $0.trimmingCharacters(in: .whitespaces) }
        let aiFailClosed = !aiProxies.isEmpty && aiProxies.contains("REJECT") && !aiProxies.contains("DIRECT")

        var aiExitName = isDedicated ? dedicatedNodeName(for: config.countryCode) : "原有 VPN 节点"
        var dailyExitName = "原有机场节点"
        if let ctl = findMihomoController() {
            var args = ["-sS", "--max-time", "3"]
            let url: String
            if let sock = ctl.unixSocket {
                args += ["--unix-socket", sock]
                url = "http://localhost/proxies"
            } else if let tcp = ctl.tcpAddress {
                if let sec = ctl.secret, !sec.isEmpty { args += ["-H", "Authorization: Bearer \(sec)"] }
                url = "http://\(tcp)/proxies"
            } else {
                url = ""
            }
            if !url.isEmpty {
                args.append(url)
                let r = run("/usr/bin/curl", args, timeout: 4)
                if r.code == 0, let data = r.stdout.data(using: .utf8),
                   let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let proxies = root["proxies"] as? [String: [String: Any]] {
                    func resolveLeaf(_ g: String) -> String? {
                        guard let grp = proxies[g], var cur = grp["now"] as? String, !cur.isEmpty else { return nil }
                        var seen: Set<String> = [g]
                        while let nextObj = proxies[cur], let nextNow = nextObj["now"] as? String, !nextNow.isEmpty, !seen.contains(nextNow) {
                            seen.insert(cur)
                            cur = nextNow
                        }
                        return cur
                    }
                    if let aiNow = resolveLeaf("🤖 AI（GPT / Claude / Gemini）") {
                        aiExitName = aiNow
                    }
                    for g in ["Proxies", "Proxy", "PROXY", "🚀 节点选择", "节点选择", "Final", "GLOBAL"] {
                        if let dNow = resolveLeaf(g), dNow != "DIRECT" && dNow != "REJECT" {
                            dailyExitName = dNow
                            break
                        }
                    }
                }
            }
        }

        let stunOk = yamlTxt.contains("AND,((NETWORK,UDP),(DST-PORT,3478),(PROCESS-NAME-REGEX,")
        let iCloudBlocked = yamlTxt.contains("DOMAIN,mask.icloud.com,REJECT")

        var tracks: [AIRoutingTrack] = []
        for p in AIProviderID.allCases {
            let domains = domainMap[p] ?? builtInFallbackDomains(for: p)
            let extraDomains: [String]
            let ipCidrs: [String]
            let processes: [String]
            switch p {
            case .openai:
                extraDomains = ["openai-api.arkoselabs.com", "client-api.arkoselabs.com"].filter { yamlTxt.contains($0) }
                ipCidrs = []
                processes = ["ChatGPT", "Codex", "codex"].filter { yamlTxt.contains("PROCESS-NAME,\($0)") }
            case .anthropic:
                extraDomains = ["withpersona.com", "persona.com"].filter { yamlTxt.contains($0) }
                ipCidrs = ["160.79.104.0/23", "153.61.224.0/22", "2607:6bc0::/48"].filter { yamlTxt.contains($0) }
                processes = ["Claude", "Claude Helper", "claude"].filter { yamlTxt.contains("PROCESS-NAME,\($0)") }
            case .gemini:
                extraDomains = ["daily-cloudcode-pa.sandbox.googleapis.com", "autopush-cloudcode-pa.sandbox.googleapis.com"].filter { yamlTxt.contains($0) }
                ipCidrs = []
                processes = ["Gemini"].filter { yamlTxt.contains("PROCESS-NAME,\($0)") }
            }

            let merged = domains + extraDomains
            var activeSet = Set<String>()
            for item in activeData.hostsByChain {
                if merged.contains(where: { hostMatchesDomain(item.host, domain: $0) }) {
                    activeSet.insert(item.host)
                }
            }

            let quicOk = yamlTxt.contains("AND,((NETWORK,UDP),(DST-PORT,443),(RULE-SET,\(p.ruleSetKey))),REJECT")
            let routeActive = clashOnline && yamlTxt.contains("RULE-SET,\(p.ruleSetKey),")
            tracks.append(AIRoutingTrack(
                id: p,
                domains: domains,
                extraDomains: extraDomains,
                ipCidrs: ipCidrs,
                processes: processes,
                activeHosts: activeSet,
                quicBlocked: quicOk,
                stunBlocked: stunOk,
                iCloudRelayBlocked: iCloudBlocked,
                routeActive: routeActive,
                probe: probeMap[p]
            ))
        }

        let df = DateFormatter()
        df.dateFormat = "HH:mm:ss"
        return RoutingDashboardSnapshot(
            tracks: tracks,
            aiExitName: aiExitName,
            aiExitIsDedicated: isDedicated,
            aiExitFailClosed: aiFailClosed,
            dailyExitName: dailyExitName,
            clashOnline: clashOnline,
            totalActiveAIConns: activeData.totalAI,
            updatedAt: df.string(from: Date())
        )
    }

    static func probeDomainRoute(_ rawInput: String, snapshot: RoutingDashboardSnapshot) -> DomainRouteProbeResult? {
        var host = rawInput.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if host.isEmpty { return nil }
        if let range = host.range(of: "://") {
            host = String(host[range.upperBound...])
        }
        if let slash = host.firstIndex(of: "/") {
            host = String(host[..<slash])
        }
        if let colon = host.firstIndex(of: ":") {
            host = String(host[..<colon])
        }
        guard !host.isEmpty else { return nil }

        // 1. Local guard
        if host == "localhost" || host.hasSuffix(".local") || host.hasPrefix("127.") || host.hasPrefix("192.168.") || host.hasPrefix("10.") {
            return DomainRouteProbeResult(
                domain: host,
                routeTitle: "🏠 本地内网直连",
                exitTarget: "DIRECT",
                matchedRule: "本地回环 / 局域网保护规则",
                accent: Color(red: 0.65, green: 0.72, blue: 0.84)
            )
        }

        // 2. Match AI tracks (MetaCubeX + custom rules)
        for track in snapshot.tracks {
            if let hit = track.domains.first(where: { hostMatchesDomain(host, domain: $0) }) {
                return DomainRouteProbeResult(
                    domain: host,
                    routeTitle: "🤖 AI 专线 · \(track.id.shortName)",
                    exitTarget: snapshot.aiExitName,
                    matchedRule: "MetaCubeX \(track.id.ruleSetKey).mrs（+\(hit)）",
                    accent: track.id.accentColor
                )
            }
            if let hit = track.extraDomains.first(where: { hostMatchesDomain(host, domain: $0) }) {
                return DomainRouteProbeResult(
                    domain: host,
                    routeTitle: "🤖 AI 专线 · \(track.id.shortName) 兜底",
                    exitTarget: snapshot.aiExitName,
                    matchedRule: "本机 Script.js 兜底规则（\(hit)）",
                    accent: track.id.accentColor
                )
            }
        }

        // 3. Common China direct suffixes
        let cnDirect = [".cn", "baidu.com", "qq.com", "weixin.qq.com", "taobao.com", "tmall.com", "jd.com", "bilibili.com", "zhihu.com", "feishu.cn", "larkoffice.com", "aliyun.com", "163.com", "douyin.com"]
        if cnDirect.contains(where: { $0.hasPrefix(".") ? host.hasSuffix($0) : hostMatchesDomain(host, domain: $0) }) {
            return DomainRouteProbeResult(
                domain: host,
                routeTitle: "🇨🇳 国内直连（不走代理）",
                exitTarget: "DIRECT",
                matchedRule: "规则模式国内直连",
                accent: Color(red: 0.19, green: 0.82, blue: 0.35)
            )
        }

        // 4. Default overseas daily airport
        return DomainRouteProbeResult(
            domain: host,
            routeTitle: "🌐 日常海外代理（不烧住宅流量）",
            exitTarget: snapshot.dailyExitName,
            matchedRule: "默认 Proxies / Final 分流",
            accent: Color(red: 0.39, green: 0.82, blue: 1.0)
        )
    }
}

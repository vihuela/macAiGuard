import Foundation
import SwiftUI
import AppKit

@MainActor
final class AppState: ObservableObject {
    @Published var config: ISPConfig = ISPConfig()
    @Published var quickPasteLine: String = ""
    @Published var ipReport: IPPurityReport? = nil
    @Published var isLoadingIP: Bool = false
    @Published var vpnSnapshot: VPNNodeSnapshot? = nil
    @Published var isLoadingVPN: Bool = false
    @Published var ipPanelTab: IPPanelTab = .dedicated
    @Published var ruleOverview: RuleSetOverview? = nil
    @Published var isCheckingRules: Bool = false
    @Published var items: [CheckItem] = []
    @Published var isScanning: Bool = false
    @Published var scanCompletedCount: Int = 0
    @Published var scanTotalCount: Int = 22
    @Published var activeScanCategory: CheckCategory? = nil
    @Published var isApplying: Bool = false
    @Published var statusBanner: String = "正在自动检查本机 AI 安全环境..."
    @Published var bannerIsError: Bool = false
    @Published var backups: [String] = []
    @Published var filterMode: FilterMode = .all
    @Published var sidebarTab: SidebarTab = .overview
    @Published var rightPaneTab: RightPaneTab = .checks
    @Published var routingSnapshot: RoutingDashboardSnapshot? = nil
    @Published var isLoadingRouting: Bool = false
    @Published var selectedAI: AIProviderID? = nil
    @Published var domainSearch: String = ""
    @Published var quickProbeInput: String = ""
    @Published var quickProbeResult: DomainRouteProbeResult? = nil
    @Published var isSetupConfigured: Bool = false
    @Published var displayMode: DisplayMode = .plain

    /// On unconfigured Macs, put "填写 / 改专线" on the left as the primary starting tab;
    /// once configured, put "安全状态" on the left.
    var orderedSidebarTabs: [SidebarTab] {
        isSetupConfigured ? [.overview, .setup] : [.setup, .overview]
    }
    @Published var privacyMode: Bool = true
    @Published var revealedKeys: Set<String> = []
    @Published var showPassword: Bool = false
    @Published var showAdvanced: Bool = false
    @Published var kycShareActive: Bool = false
    @Published var isTogglingKYC: Bool = false
    @Published var macWifiIP: String = ""
    @Published var macHotspotIP: String = ""
    @Published var liveClashPortOnline: Bool = true
    @Published var liveClashMode: String = "rule"
    @Published var availableUpdate: AppUpdateInfo? = nil
    @Published var isCheckingUpdate: Bool = false
    private var didBootstrap: Bool = false
    private var watchTimer: Timer?

    enum MenuBarSeverity {
        case healthy
        case warning
        case alert
    }

    var menuBarSeverity: MenuBarSeverity {
        if !liveClashPortOnline || (!liveClashMode.isEmpty && liveClashMode.lowercased() != "rule") || failCount > 0 {
            return .alert
        }
        if kycShareActive || warnCount > 0 {
            return .warning
        }
        return .healthy
    }

    var menuBarStatusLine: String {
        if !liveClashPortOnline {
            return "🔴 警告：Clash 代理端口未运行"
        }
        if !liveClashMode.isEmpty && liveClashMode.lowercased() != "rule" {
            return "🔴 警告：Clash 处于「\(liveClashMode)」模式，请切回规则模式"
        }
        if failCount > 0 {
            return "🔴 发现 \(failCount) 项安全异常待修复"
        }
        if kycShareActive {
            return "🟡 手机 KYC 临时共享中（用完请还原）"
        }
        if warnCount > 0 {
            return "🟡 \(passCount)/\(items.count) 通过 · \(warnCount) 项可优化"
        }
        if items.isEmpty {
            return "🛡️ AI Hydra Guard 初始化中..."
        }
        return "🟢 \(items.count)/\(items.count) 全部安全"
    }

    var isPlain: Bool { displayMode == .plain }

    func setDisplayMode(_ mode: DisplayMode) {
        displayMode = mode
        if mode == .plain {
            setBanner("已切换到「大白话模式」：隐藏底层专业术语，用通俗中文展示每项安全状态", isError: false)
        } else {
            setBanner("已切换到「专业模式」：完整展示 Clash / TUN / CIDR / ASN 等全部技术参数", isError: false)
        }
    }

    func isRevealed(_ key: String) -> Bool {
        !privacyMode || revealedKeys.contains(key)
    }

    func toggleReveal(_ key: String) {
        if !privacyMode { return }
        if revealedKeys.contains(key) {
            revealedKeys.remove(key)
        } else {
            revealedKeys.insert(key)
        }
    }

    func toggleGlobalPrivacy() {
        privacyMode.toggle()
        if privacyMode {
            revealedKeys.removeAll()
            setBanner(isPlain ? "已开启截图防泄密（专属地址自动遮罩，点一下可临时查看）" : "已开启截图隐私打码模式（IP / 网段 / 账号自动模糊，点击单项可临时查看）", isError: false)
        } else {
            setBanner(isPlain ? "已显示真实地址（发截图给别人前记得重新遮住）" : "已临时显示全部明文信息（截图分享前建议重新开启隐私模式）", isError: false)
        }
    }

    enum IPPanelTab: String, CaseIterable, Identifiable {
        case dedicated = "专属宽带"
        case currentVPN = "当前 VPN"
        var id: String { rawValue }
    }

    enum SidebarTab: String, CaseIterable, Identifiable {
        case overview = "当前总览"
        case setup = "首次 / 修改配置"
        var id: String { rawValue }
    }

    enum FilterMode: String, CaseIterable, Identifiable {
        case all = "全部"
        case issues = "待处理"
        case passed = "已通过"
        var id: String { rawValue }
    }

    var passCount: Int { items.filter { $0.status == .pass }.count }
    var failCount: Int { items.filter { $0.status == .fail }.count }
    var warnCount: Int { items.filter { $0.status == .warn }.count }

    var filteredItems: [CheckItem] {
        switch filterMode {
        case .all: return items
        case .issues: return items.filter { $0.status == .fail || $0.status == .warn }
        case .passed: return items.filter { $0.status == .pass }
        }
    }

    func bootstrap() {
        guard !didBootstrap else { return }
        didBootstrap = true
        let detected = SystemEngine.detectCurrentConfig()
        self.config = detected
        self.backups = SystemEngine.listBackups()
        let scriptTxt = (try? String(contentsOfFile: SystemEngine.scriptJsPath, encoding: .utf8)) ?? ""
        let hasDeployedGuard = detected.isISPComplete || scriptTxt.contains("AI Hydra Guard") || scriptTxt.contains("🤖 AI（GPT / Claude / Gemini）")
        self.isSetupConfigured = hasDeployedGuard
        // Auto-select tabs: already configured -> Overview (left); blank Mac -> Setup (left)
        self.sidebarTab = hasDeployedGuard ? .overview : .setup
        // Auto-select IP purity card tab: has dedicated IP -> 专属宽带; otherwise -> 当前 VPN!
        self.ipPanelTab = detected.isISPComplete ? .dedicated : .currentVPN
        refreshKYCShareStatus()
        runFullScan()
        refreshRuleSetStatus()
        refreshVPNNodePurity()
        refreshRoutingDashboard()
        if !detected.server.isEmpty {
            refreshIPPurity(forceRefresh: false)
        }
        startBackgroundWatch()
        // Silent non-blocking update check after initial scan settles
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
            self?.checkForUpdates(userInitiated: false)
        }
    }

    func checkForUpdates(userInitiated: Bool) {
        guard !isCheckingUpdate else { return }
        isCheckingUpdate = true
        let cPort = config.clashPort.isEmpty ? "7897" : config.clashPort
        if userInitiated {
            setBanner("正在检查 GitHub 最新版本...", isError: false)
        }
        Task.detached {
            let res = SystemEngine.checkLatestGitHubRelease(clashPort: cPort)
            await MainActor.run {
                self.isCheckingUpdate = false
                switch res {
                case .available(let upd):
                    self.availableUpdate = upd
                    if userInitiated {
                        self.setBanner("发现新版本 \(upd.latestVersion)，已为你打开更新页面。", isError: false)
                        self.openURL("https://ai-hydra-guard.pages.dev/")
                    }
                case .upToDate:
                    if userInitiated {
                        self.setBanner("当前已是最新版本（v\(SystemEngine.appVersion)）", isError: false)
                    }
                case .failed:
                    if userInitiated {
                        self.setBanner("无法连接 GitHub 检查更新，请稍后再试。", isError: true)
                    }
                }
            }
        }
    }

    func refreshRoutingDashboard() {
        guard !isLoadingRouting else { return }
        isLoadingRouting = true
        let cfg = config
        Task.detached {
            let snap = SystemEngine.loadRoutingDashboard(config: cfg)
            await MainActor.run {
                withAnimation(.easeOut(duration: 0.22)) {
                    self.routingSnapshot = snap
                    self.isLoadingRouting = false
                }
            }
        }
    }

    func runQuickDomainProbe() {
        guard let snap = routingSnapshot else { return }
        withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
            quickProbeResult = SystemEngine.probeDomainRoute(quickProbeInput, snapshot: snap)
        }
    }

    /// Lightweight 60s local-only watchdog (5ms unix socket + local port check, zero external network requests)
    func startBackgroundWatch() {
        watchTimer?.invalidate()
        watchTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshRuntimeWatchdog()
            }
        }
    }

    func refreshRuntimeWatchdog() {
        let cPort = config.clashPort.isEmpty ? "7897" : config.clashPort
        Task.detached {
            let alive = SystemEngine.isPortOpen("127.0.0.1", port: cPort)
            let rt = SystemEngine.getLiveClashRuntime()
            await MainActor.run {
                self.liveClashPortOnline = alive
                if let rt {
                    self.kycShareActive = rt.allowLan
                    self.liveClashMode = rt.mode
                }
            }
        }
    }

    func refreshVPNNodePurity(forceRefresh: Bool = false) {
        guard !isLoadingVPN else { return }
        isLoadingVPN = true
        let cPort = config.clashPort
        Task.detached {
            let res = SystemEngine.fetchCurrentVPNNodeReport(clashPort: cPort, forceRefresh: forceRefresh)
            await MainActor.run {
                self.isLoadingVPN = false
                if case .success(let snap) = res {
                    self.vpnSnapshot = snap
                    // If user doesn't have a dedicated IP, auto-align timezone from current VPN exit if still default
                    if self.config.server.isEmpty && !snap.report.timezone.isEmpty {
                        self.config.timezone = snap.report.timezone
                    }
                }
            }
        }
    }

    func refreshRuleSetStatus() {
        guard !isCheckingRules else { return }
        isCheckingRules = true
        let cPort = config.clashPort
        Task.detached {
            let overview = SystemEngine.checkMetaCubeXRemote(clashPort: cPort)
            await MainActor.run {
                withAnimation(.easeOut(duration: 0.18)) {
                    self.ruleOverview = overview
                    self.isCheckingRules = false
                }
            }
        }
    }

    func syncRuleSetsNow() {
        guard !isApplying else { return }
        isApplying = true
        let cPort = config.clashPort
        setBanner("正在从 MetaCubeX 同步最新 AI 域名规则集...", isError: false)
        Task.detached {
            let res = SystemEngine.syncMetaCubeX(clashPort: cPort)
            if case .success(let msg) = res, msg.contains("已更新") {
                _ = SystemEngine.reloadClashVerge(clashPort: cPort)
            }
            let overview = SystemEngine.checkMetaCubeXRemote(clashPort: cPort)
            await MainActor.run {
                self.ruleOverview = overview
                self.isApplying = false
                switch res {
                case .success(let msg): self.setBanner("AI 规则集同步完成：\(msg)", isError: false)
                case .failure(let err): self.setBanner("AI 规则集同步失败：\(err.localizedDescription)", isError: true)
                }
            }
        }
    }

    func parseQuickPaste() {
        guard let parsed = SystemEngine.parseProxyLine(quickPasteLine) else {
            setBanner("无法识别粘贴格式，请粘贴 HOST:PORT:USER:PASS 或 socks5://user:pass@host:port", isError: true)
            return
        }
        config.server = parsed.server
        config.port = parsed.port
        config.username = parsed.user
        config.password = parsed.pass
        quickPasteLine = ""
        if parsed.warnedHTTPPort {
            setBanner(isPlain ? "已自动填好，并把容易断线的 12323 端口改成了稳定的 12324！" : "已自动解析，并检测到 12323 (HTTP) 端口 —— 已自动校正为稳健的 12324 (SOCKS5) 端口！", isError: false)
        } else if privacyMode {
            setBanner(isPlain ? "已自动填好专属宽带信息（端口 \(parsed.port)），正在帮你检测干净度..." : "已自动解析静态住宅代理信息（端口 \(parsed.port)，隐私模式下隐藏 IP）", isError: false)
        } else {
            setBanner("已自动解析静态住宅代理信息（\(parsed.server):\(parsed.port)）", isError: false)
        }
        refreshIPPurity()
    }

    func refreshIPPurity(forceRefresh: Bool = false) {
        let ip = config.server.trimmingCharacters(in: .whitespacesAndNewlines)
        let cPort = config.clashPort
        guard !ip.isEmpty else {
            setBanner("请先填写静态住宅 IP 地址", isError: true)
            return
        }
        isLoadingIP = true
        Task.detached {
            let res = SystemEngine.fetchIPPurityReport(ip, clashPort: cPort, forceRefresh: forceRefresh)
            await MainActor.run {
                self.isLoadingIP = false
                switch res {
                case .success(let report):
                    self.ipReport = report
                    if !report.countryCode.isEmpty {
                        self.config.countryCode = report.countryCode
                    }
                    if !report.timezone.isEmpty {
                        self.config.timezone = report.timezone
                    }
                    let scText = report.scamalyticsScore.map { "Scamalytics \($0)分" } ?? ""
                    let pcText = report.proxyCheckRisk.map { "ProxyCheck \($0)分" } ?? ""
                    let scores = [scText, pcText].filter { !$0.isEmpty }.joined(separator: " · ")
                    self.setBanner("IP 多源纯净度体检完成：\(report.grade) 级（\(report.purityScore)分）· \(report.city), \(report.countryCode)\(scores.isEmpty ? "" : " · \(scores)")", isError: !report.isCleanResidential)
                case .failure(let err):
                    self.setBanner("IP 多源体检失败：\(err.localizedDescription)", isError: true)
                }
            }
        }
    }

    var scanProgress: Double {
        guard scanTotalCount > 0 else { return 0 }
        return min(1.0, Double(scanCompletedCount) / Double(scanTotalCount))
    }

    func runFullScan() {
        guard !isScanning && !isApplying else { return }
        isScanning = true
        let placeholders = SystemEngine.makePlaceholderItems(config: config)
        self.items = placeholders
        self.scanCompletedCount = 0
        self.scanTotalCount = placeholders.count
        self.activeScanCategory = .clashBoost
        setBanner(isPlain ? "正在帮你逐项安全体检（0/\(placeholders.count)）..." : "正在逐项巡检 3 大模块（0/\(placeholders.count)）...", isError: false)
        let currentCfg = config

        Task.detached {
            let scanned = SystemEngine.runAllChecks(config: currentCfg) { item in
                Task { @MainActor in
                    if let idx = self.items.firstIndex(where: { $0.id == item.id }) {
                        withAnimation(.easeOut(duration: 0.16)) {
                            self.items[idx] = item
                        }
                    }
                    self.scanCompletedCount = self.items.filter { $0.status != .checking }.count
                    self.activeScanCategory = self.items.first(where: { $0.status == .checking })?.category
                    self.setBanner(
                        self.isPlain
                            ? "正在检查：\(PlainCopy.categoryTitle(item.category, mode: .plain))（\(self.scanCompletedCount)/\(self.scanTotalCount)）"
                            : "正在自检：\(item.category.rawValue)（\(self.scanCompletedCount)/\(self.scanTotalCount)）",
                        isError: false
                    )
                }
            }
            let bks = SystemEngine.listBackups()
            let liveAllowLan = SystemEngine.getLiveAllowLan() ?? false
            let lanIPs = SystemEngine.detectMacLanIPs()
            await MainActor.run {
                withAnimation(.easeOut(duration: 0.2)) {
                    self.items = scanned
                    self.scanCompletedCount = scanned.count
                    self.scanTotalCount = scanned.count
                    self.activeScanCategory = nil
                    self.backups = bks
                    self.kycShareActive = liveAllowLan
                    self.macWifiIP = lanIPs.wifiIP ?? ""
                    self.macHotspotIP = lanIPs.hotspotIP ?? ""
                    self.isScanning = false
                }
                let fails = scanned.filter { $0.status == .fail }.count
                let warns = scanned.filter { $0.status == .warn }.count
                if fails == 0 && warns == 0 {
                    self.setBanner(
                        self.isPlain
                            ? "全部检查完成：\(scanned.count) 项全部安全，可以放心使用 AI！"
                            : "全量自检完成：\(scanned.count)/\(scanned.count) 全部绿灯，环境非常健康！",
                        isError: false
                    )
                } else {
                    self.setBanner(
                        self.isPlain
                            ? "检查完成：有 \(fails + warns) 项需要注意，点对应右侧按钮即可一键修好。"
                            : "自检完成：\(scanned.count - fails - warns)/\(scanned.count) 通过，\(fails) 项未配置（红灯），\(warns) 项可优化，可直接点右侧按钮修复。",
                        isError: fails > 0
                    )
                }
            }
        }
    }

    func applyAll() {
        guard !isApplying && !isScanning else { return }
        if config.hasPartialISPInput {
            sidebarTab = .setup
            setBanner(isPlain ? "独享 IP 信息只填了一半，请补齐全部字段，或清空后直接用「原有 VPN 模式」一键配好" : "静态住宅代理信息不完整，请补齐 IP/端口/用户名/密码，或清空后使用原有 VPN 模式", isError: true)
            return
        }
        isApplying = true
        let usingDedicated = config.isISPComplete
        setBanner(
            isPlain
                ? (usingDedicated ? "正在先帮你留一份备份，然后自动配好独享专线防封保护..." : "正在先备份原配置，以「原有 VPN 模式」一键开启 Clash 满血 + AI 加固...")
                : (usingDedicated ? "正在自动备份原配置并部署整套独享静态住宅防封链路..." : "正在自动备份原配置并部署 Clash 满血 + AI 通用加固（原有 VPN 模式）..."),
            isError: false
        )
        let cfg = config
        Task.detached {
            var stepsLog: [String] = []

            switch SystemEngine.applyClashConfig(config: cfg) {
            case .success(let msg): stepsLog.append(msg)
            case .failure(let err):
                await MainActor.run {
                    self.isApplying = false
                    self.setBanner("写入 Clash 配置失败：\(err.localizedDescription)", isError: true)
                }
                return
            }

            switch SystemEngine.applyClaudeGuard(config: cfg) {
            case .success(let msg): stepsLog.append(msg)
            case .failure(let err): stepsLog.append("Claude 硬熔断跳过：\(err.localizedDescription)")
            }

            let v6Info = SystemEngine.run("/usr/sbin/networksetup", ["-getinfo", cfg.activeNetworkService]).stdout
            if !v6Info.contains("IPv6: Off") {
                switch SystemEngine.disableWifiIPv6(service: cfg.activeNetworkService) {
                case .success(let msg): stepsLog.append(msg)
                case .failure(let err): stepsLog.append("IPv6 未关闭：\(err.localizedDescription)")
                }
            }

            switch SystemEngine.reloadClashVerge(clashPort: cfg.clashPort) {
            case .success(let msg): stepsLog.append(msg)
            case .failure(let err): stepsLog.append("Clash 重载提示：\(err.localizedDescription)")
            }

            _ = SystemEngine.syncMetaCubeX(clashPort: cfg.clashPort)

            let scanned = SystemEngine.runAllChecks(config: cfg)
            let bks = SystemEngine.listBackups()
            let ruleOv = SystemEngine.checkMetaCubeXRemote(clashPort: cfg.clashPort)
            let liveAllowLan = SystemEngine.getLiveAllowLan() ?? false
            let lanIPs = SystemEngine.detectMacLanIPs()
            let lastNote = stepsLog.last ?? "已完成"
            await MainActor.run {
                self.items = scanned
                self.scanCompletedCount = scanned.count
                self.scanTotalCount = scanned.count
                self.ruleOverview = ruleOv
                self.backups = bks
                self.kycShareActive = liveAllowLan
                self.macWifiIP = lanIPs.wifiIP ?? ""
                self.macHotspotIP = lanIPs.hotspotIP ?? ""
                self.isApplying = false
                let fails = scanned.filter { $0.status == .fail }.count
                self.isSetupConfigured = true
                self.ipPanelTab = self.config.isISPComplete ? .dedicated : .currentVPN
                if fails == 0 {
                    self.sidebarTab = .overview
                }
                if self.config.isISPComplete { self.refreshIPPurity() }
                self.refreshVPNNodePurity()
                self.refreshRoutingDashboard()
                self.setBanner(
                    self.isPlain
                        ? (fails == 0 ? "一键配置完成：全部项目已就绪，可以放心使用 AI！" : "配置完成，还有 \(fails) 项需要注意，可看右侧提示处理。")
                        : ("一键配置完成（\(scanned.count - fails)/\(scanned.count) 通过）：" + lastNote),
                    isError: fails > 0
                )
            }
        }
    }

    func executeFix(_ action: FixAction) {
        guard !isApplying && !isScanning else { return }
        if action == .openClashVerge {
            SystemEngine.openClashVerge()
            setBanner(isPlain ? "已帮你打开 Clash Verge，调整完点右上角「再查一遍」即可。" : "已为你打开 Clash Verge Rev，调整后点击「重新全量自检」复核。", isError: false)
            return
        }
        if action == .applyClashConfig && config.hasPartialISPInput {
            sidebarTab = .setup
            setBanner(isPlain ? "左侧独享 IP 只填了一半，请补齐或清空后再点一键配好。" : "静态住宅代理信息不完整，请补齐或清空后再写入 Clash 配置。", isError: true)
            return
        }
        isApplying = true
        let cfg = config
        let actionLabel = PlainCopy.fixButtonTitle(action, mode: displayMode)
        setBanner("正在执行：\(actionLabel)...", isError: false)
        Task.detached {
            let result: Result<String, Error>
            switch action {
            case .applyClashConfig:
                result = SystemEngine.applyClashConfig(config: cfg).flatMap { msg in
                    switch SystemEngine.reloadClashVerge(clashPort: cfg.clashPort) {
                    case .success: return .success(msg + "，并已重载 Clash")
                    case .failure(let e): return .success(msg + "（请手动重载 Clash：\(e.localizedDescription)）")
                    }
                }
            case .reloadClash:
                result = SystemEngine.reloadClashVerge(clashPort: cfg.clashPort)
            case .syncMetaCubeX:
                result = SystemEngine.syncMetaCubeX(clashPort: cfg.clashPort)
            case .disableWifiIPv6:
                result = SystemEngine.disableWifiIPv6(service: cfg.activeNetworkService)
            case .applyClaudeGuard:
                result = SystemEngine.applyClaudeGuard(config: cfg)
            case .cleanOldKeychain:
                result = SystemEngine.cleanOldKeychain()
            case .cleanDesktopCache:
                result = SystemEngine.cleanDesktopCache()
            case .openClashVerge:
                result = .success("已打开 Clash")
            }

            let scanned = SystemEngine.runAllChecks(config: cfg)
            let bks = SystemEngine.listBackups()
            let updatedRuleOv: RuleSetOverview? = (action == .syncMetaCubeX || action == .applyClashConfig)
                ? SystemEngine.checkMetaCubeXRemote(clashPort: cfg.clashPort)
                : nil
            let liveAllowLan = SystemEngine.getLiveAllowLan() ?? false
            let lanIPs = SystemEngine.detectMacLanIPs()
            await MainActor.run {
                self.items = scanned
                self.scanCompletedCount = scanned.count
                self.scanTotalCount = scanned.count
                if let ov = updatedRuleOv { self.ruleOverview = ov }
                if action == .applyClashConfig, case .success = result {
                    self.isSetupConfigured = true
                }
                if action == .applyClashConfig || action == .reloadClash || action == .syncMetaCubeX {
                    self.refreshRoutingDashboard()
                }
                self.backups = bks
                self.kycShareActive = liveAllowLan
                self.macWifiIP = lanIPs.wifiIP ?? ""
                self.macHotspotIP = lanIPs.hotspotIP ?? ""
                self.isApplying = false
                switch result {
                case .success(let msg): self.setBanner(msg, isError: false)
                case .failure(let err): self.setBanner(err.localizedDescription, isError: true)
                }
            }
        }
    }

    func requestRestoreBackupWithConfirmation() {
        guard !isApplying && !isScanning else { return }
        let currentBackups = SystemEngine.listBackups()
        self.backups = currentBackups
        guard let latest = currentBackups.first else {
            setBanner("当前没有可还原的历史配置备份", isError: false)
            return
        }
        let files = SystemEngine.backupFiles(for: latest)
        let formattedTime = SystemEngine.formatBackupStamp(latest)

        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = isPlain ? "确认恢复到上次配置备份？" : "确认还原历史配置备份？"
        alert.informativeText = """
        备份时间：\(formattedTime)
        将覆盖恢复的文件：\(files.joined(separator: "、"))

        恢复后会自动重载 Clash Verge 并重新体检。如果当前配置运行正常，点「取消」即可。
        """
        alert.addButton(withTitle: "取消")
        let restoreBtn = alert.addButton(withTitle: "确认还原")
        if #available(macOS 11.0, *) {
            restoreBtn.hasDestructiveAction = true
        }
        if alert.runModal() == .alertSecondButtonReturn {
            restoreBackup()
        }
    }

    func restoreBackup() {
        guard !isApplying && !isScanning else { return }
        isApplying = true
        let cPort = config.clashPort
        setBanner(isPlain ? "正在帮你还原到上一次备份的配置..." : "正在还原最近一次配置备份并重载 Clash...", isError: false)
        Task.detached {
            let res = SystemEngine.restoreLatestBackup()
            _ = SystemEngine.reloadClashVerge(clashPort: cPort)
            let detected = SystemEngine.detectCurrentConfig()
            let scriptTxt = (try? String(contentsOfFile: SystemEngine.scriptJsPath, encoding: .utf8)) ?? ""
            let hasDeployedGuard = detected.isISPComplete || scriptTxt.contains("AI Hydra Guard") || scriptTxt.contains("🤖 AI（GPT / Claude / Gemini）")
            let scanned = SystemEngine.runAllChecks(config: detected)
            let ruleOv = SystemEngine.checkMetaCubeXRemote(clashPort: detected.clashPort)
            let liveAllowLan = SystemEngine.getLiveAllowLan() ?? false
            let lanIPs = SystemEngine.detectMacLanIPs()
            await MainActor.run {
                self.config = detected
                self.isSetupConfigured = hasDeployedGuard
                self.sidebarTab = hasDeployedGuard ? .overview : .setup
                self.ipPanelTab = detected.isISPComplete ? .dedicated : .currentVPN
                self.items = scanned
                self.scanCompletedCount = scanned.count
                self.scanTotalCount = scanned.count
                self.ruleOverview = ruleOv
                self.kycShareActive = liveAllowLan
                self.macWifiIP = lanIPs.wifiIP ?? ""
                self.macHotspotIP = lanIPs.hotspotIP ?? ""
                self.isApplying = false
                if !detected.server.isEmpty { self.refreshIPPurity() }
                self.refreshVPNNodePurity()
                self.refreshRoutingDashboard()
                switch res {
                case .success(let msg): self.setBanner(msg, isError: false)
                case .failure(let err): self.setBanner(err.localizedDescription, isError: true)
                }
            }
        }
    }

    func copyText(_ text: String, label: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        setBanner("已复制\(label)到剪贴板", isError: false)
    }

    func refreshKYCShareStatus() {
        let cPort = config.clashPort.isEmpty ? "7897" : config.clashPort
        Task.detached {
            let alive = SystemEngine.isPortOpen("127.0.0.1", port: cPort)
            let rt = SystemEngine.getLiveClashRuntime()
            let ips = SystemEngine.detectMacLanIPs()
            await MainActor.run {
                self.liveClashPortOnline = alive
                self.kycShareActive = rt?.allowLan ?? false
                self.liveClashMode = rt?.mode ?? ""
                self.macWifiIP = ips.wifiIP ?? ""
                self.macHotspotIP = ips.hotspotIP ?? ""
            }
        }
    }

    func toggleTemporaryKYCShare(enable: Bool) {
        guard !isTogglingKYC else { return }
        isTogglingKYC = true
        setBanner(
            enable
                ? (isPlain ? "正在临时开启手机同 IP 共享（不改动任何配置文件）..." : "正在通过 Mihomo 运行时 API 临时开启 allow-lan...")
                : (isPlain ? "正在关闭临时手机共享并还原安全状态..." : "正在还原 Mihomo 运行时 allow-lan=false..."),
            isError: false
        )
        Task.detached {
            let res = SystemEngine.setTemporaryKYCShare(enabled: enable)
            let live = SystemEngine.getLiveAllowLan() ?? false
            let ips = SystemEngine.detectMacLanIPs()
            await MainActor.run {
                self.kycShareActive = live
                self.macWifiIP = ips.wifiIP ?? ""
                self.macHotspotIP = ips.hotspotIP ?? ""
                self.isTogglingKYC = false
                switch res {
                case .success(let msg):
                    self.setBanner(msg, isError: false)
                    if !self.isScanning && !self.isApplying {
                        self.runFullScan()
                    }
                case .failure(let err):
                    self.setBanner(err.localizedDescription, isError: true)
                }
            }
        }
    }

    func openInternetSharingSettings() {
        SystemEngine.openInternetSharingSettings()
        setBanner(isPlain ? "已打开系统「互联网共享」页面，如需用 Mac 开热点给手机连可在此开启。" : "已打开 macOS 系统设置 → 互联网共享。", isError: false)
    }

    func openURL(_ urlString: String) {
        if let url = URL(string: urlString) {
            NSWorkspace.shared.open(url)
        }
    }

    private func setBanner(_ text: String, isError: Bool) {
        statusBanner = text
        bannerIsError = isError
    }
}

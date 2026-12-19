import SwiftUI
import AppKit

/// Telegram-style animated particle spoiler: twinkling drifting stardust veil by default;
/// click to smoothly disperse particles and reveal the value (click again to re-hide).
struct SpoilerValue: View {
    let text: String
    let isRevealed: Bool
    var font: Font = .system(size: 11, weight: .semibold, design: .monospaced)
    var color: Color = Color.white.opacity(0.92)
    let onTap: () -> Void

    @State private var isHovered = false

    var body: some View {
        ZStack(alignment: .leading) {
            Text(text)
                .font(font)
                .foregroundColor(color)
                .lineLimit(1)
                .truncationMode(.tail)
                .blur(radius: isRevealed ? 0 : 7.0)
                .opacity(isRevealed ? 1 : 0.30)

            // Animated Telegram-style shimmering particle cloud overlay
            TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: isRevealed)) { timeline in
                let t = timeline.date.timeIntervalSinceReferenceDate
                ZStack {
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(Color(red: 0.11, green: 0.18, blue: 0.29).opacity(isHovered ? 0.74 : 0.86))

                    Canvas { ctx, size in
                        guard size.width > 4 && size.height > 4 else { return }

                        // 1. Subtle diagonal shimmer wave sweeping across the spoiler
                        let waveCycle = (t * 0.45).truncatingRemainder(dividingBy: 1.8) - 0.4
                        let waveX = CGFloat(waveCycle) * size.width
                        let shimmerRect = CGRect(x: waveX - 28, y: 0, width: 56, height: size.height)
                        ctx.fill(
                            Path(shimmerRect),
                            with: .linearGradient(
                                Gradient(colors: [
                                    .clear,
                                    Color(red: 0.45, green: 0.85, blue: 1.0).opacity(0.14),
                                    .clear
                                ]),
                                startPoint: CGPoint(x: shimmerRect.minX, y: 0),
                                endPoint: CGPoint(x: shimmerRect.maxX, y: size.height)
                            )
                        )

                        // 2. Drifting & twinkling Telegram spoiler particles
                        let count = max(18, min(95, Int((size.width * size.height) / 34.0)))
                        for i in 0..<count {
                            // Deterministic pseudo-random seed per particle
                            let s1 = Double((i * 73 + 19) % 997) / 997.0
                            let s2 = Double((i * 151 + 43) % 991) / 991.0
                            let s3 = Double((i * 211 + 89) % 983) / 983.0

                            let vx = (s1 - 0.5) * 14.0      // gentle horizontal drift px/s
                            let vy = (s2 - 0.5) * 9.0       // gentle vertical drift px/s
                            let phase = s3 * Double.pi * 2.0
                            let freq = 2.6 + s1 * 2.8       // twinkle speed

                            // Wrap smoothly inside pill bounds
                            let rawX = (s1 * Double(size.width) + vx * t).truncatingRemainder(dividingBy: Double(size.width))
                            let rawY = (s2 * Double(size.height) + vy * t + sin(t * 1.9 + phase) * 2.0).truncatingRemainder(dividingBy: Double(size.height))
                            let px = CGFloat(rawX < 0 ? rawX + Double(size.width) : rawX)
                            let py = CGFloat(rawY < 0 ? rawY + Double(size.height) : rawY)

                            let twinkle = 0.5 + 0.5 * sin(t * freq + phase)
                            let alpha = 0.18 + 0.76 * twinkle
                            let radius = CGFloat(0.85 + 0.85 * twinkle)

                            let dotColor: Color = (i % 5 == 0)
                                ? Color.white.opacity(alpha)
                                : ((i % 3 == 0)
                                    ? Color(red: 0.35, green: 0.92, blue: 0.78).opacity(alpha)
                                    : Color(red: 0.52, green: 0.84, blue: 1.0).opacity(alpha))

                            let dotRect = CGRect(x: px - radius, y: py - radius, width: radius * 2, height: radius * 2)
                            ctx.fill(Path(ellipseIn: dotRect), with: .color(dotColor))
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .stroke(Color(red: 0.35, green: 0.78, blue: 0.98).opacity(isHovered ? 0.62 : 0.28), lineWidth: 0.9)
                )
            }
            .scaleEffect(isRevealed ? 1.05 : 1.0)
            .opacity(isRevealed ? 0.0 : 1.0)
            .allowsHitTesting(!isRevealed)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                onTap()
            }
        }
        .onHover { h in
            isHovered = h
            if h { NSCursor.pointingHand.push() } else { NSCursor.pop() }
        }
        .help(isRevealed ? "点击重新隐藏（粒子重新聚合）" : "已开启 Telegram 粒子打码 · 点击散开查看")
    }
}

struct ContentView: View {
    @StateObject private var state = AppState()
    @State private var hoverXBadge = false

    private let bgDark = Color(red: 0.043, green: 0.067, blue: 0.125)
    private let sidebarBg = Color(red: 0.055, green: 0.082, blue: 0.149)
    private let cardBg = Color(red: 0.078, green: 0.114, blue: 0.194)
    private let borderSubtle = Color.white.opacity(0.10)
    private let cyan = Color(red: 0.22, green: 0.74, blue: 0.97)
    private let emerald = Color(red: 0.20, green: 0.83, blue: 0.60)

    var body: some View {
        VStack(spacing: 0) {
            topHeaderBar
            Divider().background(Color.white.opacity(0.08))

            HStack(spacing: 0) {
                leftSidebar
                    .frame(width: 376)
                    .background(sidebarBg)

                Divider().background(Color.white.opacity(0.08))

                rightChecklistPane
            }

            Divider().background(Color.white.opacity(0.08))
            bottomStatusBanner
        }
        .background(bgDark)
        .preferredColorScheme(.dark)
        .frame(minWidth: 1180, minHeight: 790)
        .onAppear {
            state.bootstrap()
        }
    }

    // MARK: - Top Header
    private var topHeaderBar: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [cyan.opacity(0.24), Color(red: 0.51, green: 0.55, blue: 0.97).opacity(0.24)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .stroke(cyan.opacity(0.48), lineWidth: 1)
                    )
                Image(systemName: "shield.checkered")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(LinearGradient(colors: [cyan, emerald], startPoint: .topLeading, endPoint: .bottomTrailing))
            }
            .frame(width: 38, height: 38)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text("AI Hydra Guard")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(.white)
                    Text("AI 九头蛇守卫")
                        .font(.system(size: 11, weight: .semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(cyan.opacity(0.16))
                        .foregroundColor(Color(red: 0.49, green: 0.83, blue: 0.99))
                        .clipShape(Capsule())
                }
                Text("GPT · Gemini · Claude 独享住宅专线 + 多源 IP 体检 + 双层硬熔断")
                    .font(.system(size: 11.5))
                    .foregroundColor(.secondary)
            }

            Spacer()

            // Global Screenshot Privacy Mask Toggle (ON by default)
            Button(action: {
                withAnimation(.easeInOut(duration: 0.16)) {
                    state.toggleGlobalPrivacy()
                }
            }) {
                HStack(spacing: 5) {
                    Image(systemName: state.privacyMode ? "eye.slash.fill" : "eye.fill")
                        .font(.system(size: 11.5))
                    Text(state.privacyMode ? "隐私打码中" : "明文显示中")
                        .font(.system(size: 12, weight: .semibold))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .foregroundColor(state.privacyMode ? cyan : CheckStatus.warn.color)
                .background((state.privacyMode ? cyan : CheckStatus.warn.color).opacity(0.14))
                .overlay(Capsule().stroke((state.privacyMode ? cyan : CheckStatus.warn.color).opacity(0.38), lineWidth: 1))
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .help("开启时默认隐藏 IP / 网段 / 账号便于安全截图，点击单项可临时查看")

            if !state.items.isEmpty {
                HStack(spacing: 7) {
                    Circle()
                        .fill(state.failCount == 0 ? CheckStatus.pass.color : CheckStatus.fail.color)
                        .frame(width: 8.5, height: 8.5)
                    if state.failCount == 0 && state.warnCount == 0 {
                        Text("\(state.passCount)/\(state.items.count) 全部绿灯")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundColor(CheckStatus.pass.color)
                    } else {
                        Text("\(state.passCount)/\(state.items.count) 通过 · \(state.failCount) 项报红")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundColor(state.failCount > 0 ? CheckStatus.fail.color : CheckStatus.warn.color)
                    }
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 5)
                .background(Color.white.opacity(0.06))
                .overlay(Capsule().stroke(Color.white.opacity(0.12), lineWidth: 1))
                .clipShape(Capsule())
            }

            Button(action: {
                state.runFullScan()
                state.refreshRuleSetStatus()
                if !state.config.server.isEmpty { state.refreshIPPurity() }
            }) {
                HStack(spacing: 5) {
                    if state.isScanning {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: "arrow.clockwise")
                    }
                    Text("重新自检")
                }
                .font(.system(size: 12, weight: .semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color(red: 0.15, green: 0.48, blue: 0.85))
            .disabled(state.isScanning || state.isApplying)

            if !state.backups.isEmpty {
                Button(action: { state.restoreBackup() }) {
                    Label("还原备份", systemImage: "arrow.uturn.backward")
                        .font(.system(size: 12, weight: .medium))
                }
                .buttonStyle(.bordered)
                .disabled(state.isApplying)
                .help("还原最近一次备份（\(state.backups.first ?? "")）")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(sidebarBg)
    }

    // MARK: - Left Sidebar
    private var leftSidebar: some View {
        VStack(spacing: 0) {
            Picker("", selection: $state.sidebarTab) {
                ForEach(AppState.SidebarTab.allCases) { tab in
                    Text(tab.rawValue).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 9)

            Divider().background(Color.white.opacity(0.07))

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if state.sidebarTab == .overview {
                        overviewTabContent
                    } else {
                        setupTabContent
                    }
                }
                .padding(12)
            }
        }
    }

    // MARK: - Tab 1: Overview
    @ViewBuilder
    private var overviewTabContent: some View {
        if state.config.server.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(CheckStatus.warn.color)
                    Text("尚未配置独享静态住宅代理")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(.white)
                }
                Text("切换到「首次 / 修改配置」标签页，粘贴购买的静态住宅代理（HOST:PORT:USER:PASS），即可一键完成全套防封配置。")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button(action: { state.sidebarTab = .setup }) {
                    Label("前往首次配置向导", systemImage: "arrow.right.circle.fill")
                        .font(.system(size: 12.5, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                }
                .buttonStyle(.borderedProminent)
                .tint(cyan)
            }
            .padding(14)
            .background(cardBg)
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(CheckStatus.warn.color.opacity(0.4), lineWidth: 1))
            .cornerRadius(12)
        } else {
            ipPurityCard
            aiRulesetStatusCard
            currentConfigSummaryCard
        }
    }

    // Compact MetaCubeX AI Domain Ruleset Freshness Card
    private var aiRulesetStatusCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Label("AI 域名规则集（MetaCubeX）", systemImage: "arrow.triangle.2.circlepath.circle.fill")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(.white)
                Spacer()

                if state.isCheckingRules {
                    ProgressView().controlSize(.mini)
                } else if let ov = state.ruleOverview {
                    if ov.allUpToDate {
                        Text("已是最新")
                            .font(.system(size: 10.5, weight: .bold))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(emerald.opacity(0.18))
                            .foregroundColor(emerald)
                            .clipShape(Capsule())
                    } else if ov.hasUpdate {
                        Button("立即更新") { state.syncRuleSetsNow() }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.mini)
                            .tint(Color(red: 0.85, green: 0.56, blue: 0.12))
                            .disabled(state.isApplying)
                    } else {
                        Text("本地缓存")
                            .font(.system(size: 10.5, weight: .semibold))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Color.white.opacity(0.08))
                            .foregroundColor(.secondary)
                            .clipShape(Capsule())
                    }
                }

                Button(action: { state.refreshRuleSetStatus() }) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 10.5))
                }
                .buttonStyle(.borderless)
                .foregroundColor(.secondary)
                .disabled(state.isCheckingRules)
                .help("对比 GitHub MetaCubeX/meta-rules-dat 校验是否为最新")
            }

            if let ov = state.ruleOverview {
                HStack(spacing: 7) {
                    ForEach(ov.entries) { entry in
                        ruleEntryTile(entry)
                    }
                }
                HStack {
                    Text("每 24h 自动更新 · 校验于 \(ov.checkedAt)")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                    Spacer()
                    if !ov.hasUpdate {
                        Button("强制同步") { state.syncRuleSetsNow() }
                            .buttonStyle(.borderless)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(cyan.opacity(0.85))
                            .disabled(state.isApplying)
                    }
                }
            } else {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.mini)
                    Text("正在与 GitHub MetaCubeX 比对 OpenAI / Anthropic / Gemini 规则...")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
                .padding(.vertical, 4)
            }
        }
        .padding(11)
        .background(cardBg)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(
                    (state.ruleOverview?.hasUpdate == true) ? CheckStatus.warn.color.opacity(0.45) : borderSubtle,
                    lineWidth: 1
                )
        )
        .cornerRadius(12)
    }

    private func ruleEntryTile(_ entry: RuleSetEntry) -> some View {
        let color: Color
        let badge: String
        switch entry.state {
        case .upToDate:
            color = emerald; badge = "最新"
        case .updateAvailable:
            color = CheckStatus.warn.color; badge = "有新版"
        case .missing:
            color = CheckStatus.fail.color; badge = "缺失"
        case .offlineCached:
            color = cyan; badge = "缓存"
        }
        return VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                Circle().fill(color).frame(width: 6, height: 6)
                Text(entry.label)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(1)
            }
            Text("\(badge) · \(entry.localBytes)B")
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .foregroundColor(color)
                .lineLimit(1)
            Text(entry.updatedAt)
                .font(.system(size: 9.5, design: .monospaced))
                .foregroundColor(.secondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.black.opacity(0.24))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(color.opacity(0.24), lineWidth: 1))
        .cornerRadius(8)
    }

    // Multi-Source IP Purity Card (Clean, No External Link, Telegram Spoiler Masking on IP/CIDR/Zip)
    private var ipPurityCard: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                Label("IP 纯净度多源体检", systemImage: "waveform.path.ecg")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(cyan)
                Spacer()
                Button(action: { state.refreshIPPurity() }) {
                    HStack(spacing: 4) {
                        if state.isLoadingIP {
                            ProgressView().controlSize(.mini)
                        } else {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 10.5))
                        }
                        Text("重测")
                            .font(.system(size: 11, weight: .semibold))
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
                .disabled(state.isLoadingIP)
            }

            if let r = state.ipReport {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(r.gradeColor.opacity(0.16))
                            .overlay(
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .stroke(r.gradeColor.opacity(0.55), lineWidth: 1.5)
                            )
                        VStack(spacing: 0) {
                            Text("\(r.grade) 级")
                                .font(.system(size: 19, weight: .heavy))
                                .foregroundColor(r.gradeColor)
                            Text("\(r.purityScore) 分")
                                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                .foregroundColor(r.gradeColor.opacity(0.9))
                        }
                    }
                    .frame(width: 64, height: 56)

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            SpoilerValue(
                                text: r.ip,
                                isRevealed: state.isRevealed("hero_ip"),
                                font: .system(size: 15.5, weight: .bold, design: .monospaced),
                                color: .white,
                                onTap: { state.toggleReveal("hero_ip") }
                            )
                            Button(action: { state.copyText(r.ip, label: "静态住宅 IP") }) {
                                Image(systemName: "doc.on.doc")
                                    .font(.system(size: 11))
                            }
                            .buttonStyle(.borderless)
                            .foregroundColor(.secondary)
                            .help("复制 IP")
                        }
                        Text(r.gradeLabel)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(r.gradeColor)
                        Text("\(r.city), \(r.regionName) · \(r.countryCode)")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }

                // 3-Column Fraud & Risk Scores (renamed to 欺诈评分)
                HStack(spacing: 8) {
                    scoreMetricBox(
                        title: "欺诈评分",
                        value: r.scamalyticsScore.map { "\($0)/100" } ?? "--",
                        sub: r.scamalyticsRisk.map { $0 == "low" ? "低风险" : $0 } ?? "查询中",
                        good: (r.scamalyticsScore ?? 0) <= 15
                    )
                    scoreMetricBox(
                        title: "代理风险",
                        value: r.proxyCheckRisk.map { "\($0)/100" } ?? "--",
                        sub: r.proxyCheckProxy ? "标记代理" : "无代理",
                        good: !r.proxyCheckProxy && (r.proxyCheckRisk ?? 0) <= 15
                    )
                    scoreMetricBox(
                        title: "属性核验",
                        value: r.hosting ? "机房段" : "非机房",
                        sub: r.ipApiProxy ? "Proxy" : "原生ISP",
                        good: !r.hosting && !r.ipApiProxy
                    )
                }

                // 6-Cell Metadata Grid (CIDR masked with Telegram spoiler by default!)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 7) {
                    spoilerMetaCell("IP 范围 (CIDR)", r.cidrRange.isEmpty ? "—" : r.cidrRange, key: "cidr_range")
                    metaCell("时区对齐", r.timezone)
                    metaCell("ASN 自治系统", r.asn.isEmpty ? "—" : r.asn)
                    metaCell("ISP 运营商", r.isp.isEmpty ? "—" : r.isp)
                    metaCell("所属组织", r.org.isEmpty ? "—" : r.org)
                    metaCell("同段异常 / rDNS", "\(r.devicesOnIP ?? 0)/\(r.devicesOnSubnet ?? 0) · \(r.rdns.isEmpty ? "无PTR" : r.rdns)")
                }

                // Cross-source location verification bar
                HStack(spacing: 6) {
                    Text("多源交叉:")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(.secondary)
                    Text("ip-api \(r.ipApiLocation)")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundColor(emerald)
                    Text("·")
                        .foregroundColor(.secondary)
                    Text("ProxyCheck \(r.proxyCheckLocation)")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundColor(emerald)
                }
                .lineLimit(1)
            } else {
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    Text("正在并行查询多源 IP 纯净度与欺诈评分...")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                .padding(.vertical, 12)
            }
        }
        .padding(13)
        .background(
            LinearGradient(
                colors: [Color(red: 0.082, green: 0.125, blue: 0.215), cardBg],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        )
        .overlay(RoundedRectangle(cornerRadius: 13).stroke(cyan.opacity(0.32), lineWidth: 1))
        .cornerRadius(13)
    }

    private var currentConfigSummaryCard: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Label("当前已配链路摘要", systemImage: "link.circle.fill")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(.white)
                Spacer()
                Button("修改配置") { state.sidebarTab = .setup }
                    .buttonStyle(.borderless)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(cyan)
            }

            HStack(spacing: 6) {
                summaryChip("SOCKS5 :\(state.config.port)", color: emerald)
                summaryChip("Clash :\(state.config.clashPort)", color: cyan)
                summaryChip("网卡 \(state.config.activeNetworkService)", color: Color(red: 0.65, green: 0.71, blue: 0.99))
            }
            let safeClaudePath = state.config.realClaudePath.replacingOccurrences(of: SystemEngine.homeDir, with: "~")
            Text("Claude 二进制: \(safeClaudePath)")
                .font(.system(size: 11, design: .monospaced))
                .foregroundColor(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .padding(11)
        .background(cardBg)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(borderSubtle, lineWidth: 1))
        .cornerRadius(12)
    }

    // MARK: - Tab 2: First-time Setup / Edit Config
    @ViewBuilder
    private var setupTabContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("快捷粘贴解析（IPRoyal 等）", systemImage: "doc.on.clipboard")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(Color(red: 0.49, green: 0.83, blue: 0.99))

            HStack(spacing: 6) {
                TextField("粘贴 HOST:PORT:USER:PASS", text: $state.quickPasteLine)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 12, design: .monospaced))
                Button("解析") { state.parseQuickPaste() }
                    .buttonStyle(.bordered)
                    .disabled(state.quickPasteLine.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            Text("支持一键拆解，若粘入 12323(HTTP) 会自动校正为 12324(SOCKS5)。")
                .font(.system(size: 11))
                .foregroundColor(.secondary)
        }
        .padding(12)
        .background(cardBg)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(borderSubtle, lineWidth: 1))
        .cornerRadius(12)

        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("静态住宅代理参数", systemImage: "network")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.white)
                Spacer()
                if state.config.isISPComplete {
                    Text("已填写")
                        .font(.system(size: 10.5, weight: .bold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(emerald.opacity(0.18))
                        .foregroundColor(emerald)
                        .clipShape(Capsule())
                }
            }

            labeledField("静态住宅 IP") {
                HStack(spacing: 6) {
                    TextField("例如 203.0.113.10", text: $state.config.server)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 12.5, design: .monospaced))
                    Button("测纯净度") { state.refreshIPPurity() }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                }
            }

            if let r = state.ipReport {
                HStack(spacing: 6) {
                    Image(systemName: r.isCleanResidential ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundColor(r.gradeColor)
                    Text("\(r.grade)级(\(r.purityScore)分) · \(r.summaryLine)")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white.opacity(0.04))
                .cornerRadius(8)
            }

            HStack(spacing: 10) {
                labeledField("SOCKS5 端口") {
                    TextField("12324", text: $state.config.port)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 12.5, design: .monospaced))
                }
                .frame(width: 110)

                labeledField("时区（自动对齐）") {
                    TextField("America/Los_Angeles", text: $state.config.timezone)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 12, design: .monospaced))
                }
            }

            if state.config.port.trimmingCharacters(in: .whitespaces) == "12323" {
                Text("⚠️ 警告：IPRoyal 12323(HTTP) 实测连 Claude/Gemini 会断开，请改为 12324(SOCKS5)！")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(CheckStatus.fail.color)
            }

            labeledField("代理用户名") {
                if state.privacyMode && !state.isRevealed("setup_user") && !state.config.username.isEmpty {
                    SpoilerValue(
                        text: state.config.username,
                        isRevealed: false,
                        font: .system(size: 12.5, design: .monospaced),
                        onTap: { state.toggleReveal("setup_user") }
                    )
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.black.opacity(0.25))
                    .cornerRadius(6)
                } else {
                    TextField("输入代理用户名", text: $state.config.username)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 12.5, design: .monospaced))
                }
            }

            labeledField("代理密码") {
                HStack(spacing: 6) {
                    if state.showPassword {
                        TextField("输入代理密码", text: $state.config.password)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 12.5, design: .monospaced))
                    } else {
                        SecureField("输入代理密码", text: $state.config.password)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 12.5, design: .monospaced))
                    }
                    Button(action: { state.showPassword.toggle() }) {
                        Image(systemName: state.showPassword ? "eye.slash" : "eye")
                    }
                    .buttonStyle(.borderless)
                    .foregroundColor(.secondary)
                }
            }

            DisclosureGroup("本机路径与高级探测（已自动识别）", isExpanded: $state.showAdvanced) {
                VStack(alignment: .leading, spacing: 8) {
                    labeledField("Clash 本地端口") {
                        TextField("7897", text: $state.config.clashPort)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 12, design: .monospaced))
                    }
                    labeledField("真实 Claude 二进制路径") {
                        TextField("/opt/homebrew/bin/claude", text: $state.config.realClaudePath)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 11.5, design: .monospaced))
                    }
                    labeledField("当前活跃网卡") {
                        TextField("Wi-Fi", text: $state.config.activeNetworkService)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 12))
                    }
                }
                .padding(.top, 6)
            }
            .font(.system(size: 12, weight: .medium))
            .foregroundColor(.secondary)

            Button(action: { state.applyAll() }) {
                HStack {
                    if state.isApplying {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: "bolt.shield.fill")
                    }
                    Text(state.isApplying ? "正在部署配置并自检..." : "一键应用全部配置并自检")
                        .font(.system(size: 13.5, weight: .bold))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color(red: 0.06, green: 0.65, blue: 0.50))
            .disabled(state.isApplying || !state.config.isISPComplete || state.config.port.trimmingCharacters(in: .whitespaces) == "12323")

            Text("写入前自动备份原配置至 ~/.ai-hydra-guard-backups/，随时可点右上角还原。")
                .font(.system(size: 10.5))
                .foregroundColor(.secondary)
        }
        .padding(14)
        .background(cardBg)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(borderSubtle, lineWidth: 1))
        .cornerRadius(12)

        manualIsolationCard
    }

    private var manualIsolationCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("手动隔离 2 步与四条红线", systemImage: "hand.raised.fill")
                .font(.system(size: 12.5, weight: .bold))
                .foregroundColor(Color(red: 0.99, green: 0.73, blue: 0.45))

            VStack(alignment: .leading, spacing: 4) {
                Text("1. RoxyBrowser：代理填 SOCKS5 127.0.0.1:\(state.config.clashPort)，时区自定义 \(state.config.timezone)，禁定位与 WebRTC。")
                Text("2. 首次 CLI 授权：绝不在主力 Chrome 授权！终端运行下方命令，把链接粘进 RoxyBrowser 点 Authorize：")
            }
            .font(.system(size: 11))
            .foregroundColor(.secondary)
            .fixedSize(horizontal: false, vertical: true)

            HStack {
                Text("BROWSER=echo claude auth login --claudeai")
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundColor(Color(red: 0.73, green: 0.90, blue: 0.99))
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer()
                Button("复制") {
                    state.copyText("BROWSER=echo claude auth login --claudeai", label: "OAuth 桥接命令")
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
            }
            .padding(7)
            .background(Color.black.opacity(0.35))
            .cornerRadius(7)

            Divider().background(Color.white.opacity(0.08))

            VStack(alignment: .leading, spacing: 3) {
                Text("• Clash 顶部永远保持「规则模式」，切地区只改 Proxies")
                Text("• 住宅出口严禁切 IPRoyal HTTP 12323")
                Text("• 别乱领 Claude 官方送的免费额度（「鸡蛋」）")
                Text("• 主力 Chrome 永不登录 Claude，绝不共 IP 帮他人注册")
            }
            .font(.system(size: 10.8))
            .foregroundColor(Color.white.opacity(0.74))
        }
        .padding(12)
        .background(Color(red: 0.12, green: 0.09, blue: 0.11))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(red: 0.97, green: 0.45, blue: 0.32).opacity(0.32), lineWidth: 1))
        .cornerRadius(12)
    }

    // MARK: - Right Checklist Pane (Compact 2-Column Bento Grid — Fits in One Screenshot!)
    private var rightChecklistPane: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Text("全链路防封与性能逐项巡检")
                    .font(.system(size: 14.5, weight: .bold))
                    .foregroundColor(.white)
                Text("双列全景视图")
                    .font(.system(size: 10.5, weight: .semibold))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Color.white.opacity(0.07))
                    .foregroundColor(.secondary)
                    .clipShape(Capsule())
                Spacer()
                Picker("", selection: $state.filterMode) {
                    ForEach(AppState.FilterMode.allCases) { mode in
                        Text(filterLabel(mode)).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 250)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)

            // Overall Live Scan Progress Strip (slides in cleanly during scan)
            if state.isScanning {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.mini)
                        Text(state.activeScanCategory.map { "正在扫描：\($0.rawValue)" } ?? "正在收尾汇总...")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(cyan)
                        Spacer()
                        Text("\(state.scanCompletedCount) / \(state.scanTotalCount)  (\(Int(state.scanProgress * 100))%)")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(emerald)
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.white.opacity(0.08))
                            Capsule()
                                .fill(LinearGradient(colors: [cyan, emerald], startPoint: .leading, endPoint: .trailing))
                                .frame(width: max(8, geo.size.width * state.scanProgress))
                                .animation(.easeOut(duration: 0.2), value: state.scanProgress)
                        }
                    }
                    .frame(height: 5)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(cyan.opacity(0.07))
                .overlay(Rectangle().frame(height: 1).foregroundColor(cyan.opacity(0.18)), alignment: .bottom)
                .transition(.move(edge: .top).combined(with: .opacity))
            }

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    ForEach(CheckCategory.allCases) { cat in
                        let catItems = state.filteredItems.filter { $0.category == cat }
                        if !catItems.isEmpty {
                            categorySection(cat, items: catItems)
                        }
                    }

                    if state.filteredItems.isEmpty && !state.isScanning {
                        VStack(spacing: 8) {
                            Image(systemName: "checkmark.seal.fill")
                                .font(.system(size: 36))
                                .foregroundColor(CheckStatus.pass.color)
                            Text(state.filterMode == .issues ? "太棒了！当前没有任何报红或待处理项" : "暂无检查结果")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 80)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            }
        }
    }

    private func categorySection(_ category: CheckCategory, items: [CheckItem]) -> some View {
        let total = items.count
        let doneCount = items.filter { $0.status != .checking }.count
        let passedInCat = items.filter { $0.status == .pass }.count
        let failedInCat = items.filter { $0.status == .fail }.count
        let isCatChecking = doneCount < total
        let isActiveCat = state.activeScanCategory == category
        let catProgress = total > 0 ? Double(doneCount) / Double(total) : 0

        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 7) {
                Image(systemName: category.icon)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(isActiveCat ? emerald : cyan)
                Text(category.rawValue)
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(Color(red: 0.89, green: 0.93, blue: 0.98))
                Spacer()

                if isCatChecking {
                    HStack(spacing: 7) {
                        // Mini per-category progress bar
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.white.opacity(0.09))
                                .frame(width: 66, height: 5)
                            Capsule()
                                .fill(LinearGradient(colors: [cyan, emerald], startPoint: .leading, endPoint: .trailing))
                                .frame(width: max(isActiveCat ? 10 : 0, 66 * catProgress), height: 5)
                                .animation(.easeOut(duration: 0.18), value: doneCount)
                        }
                        if isActiveCat {
                            ProgressView().controlSize(.mini)
                            Text("检测中 \(doneCount)/\(total)")
                                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                .foregroundColor(cyan)
                        } else {
                            Text("等待检测 0/\(total)")
                                .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                                .foregroundColor(.secondary)
                        }
                    }
                } else {
                    HStack(spacing: 6) {
                        // Completed mini bar (green if all pass, coral/amber if issues)
                        Capsule()
                            .fill(passedInCat == total ? CheckStatus.pass.color : (failedInCat > 0 ? CheckStatus.fail.color : CheckStatus.warn.color))
                            .frame(width: 28, height: 4)
                        Text("\(passedInCat)/\(total) 通过")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(passedInCat == total ? CheckStatus.pass.color : (failedInCat > 0 ? CheckStatus.fail.color : CheckStatus.warn.color))
                    }
                }
            }

            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)],
                alignment: .leading,
                spacing: 7
            ) {
                ForEach(items) { item in
                    checkGridCard(item)
                }
            }
        }
    }

    private func checkGridCard(_ item: CheckItem) -> some View {
        let hasSensitiveIP = containsIPv4(item.detail)
        let isItemChecking = item.status == .checking
        return VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .top, spacing: 8) {
                if isItemChecking {
                    ProgressView()
                        .controlSize(.small)
                        .frame(width: 15, height: 15)
                        .padding(.top, 1)
                } else {
                    Image(systemName: item.status.icon)
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundColor(item.status.color)
                        .padding(.top, 1)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(isItemChecking ? Color.white.opacity(0.75) : .white)
                        .lineLimit(1)
                        .truncationMode(.tail)

                    if !item.detail.isEmpty {
                        if hasSensitiveIP {
                            SpoilerValue(
                                text: item.detail,
                                isRevealed: state.isRevealed("item_\(item.id)"),
                                font: .system(size: 10.5, design: .monospaced),
                                color: Color.white.opacity(0.68),
                                onTap: { state.toggleReveal("item_\(item.id)") }
                            )
                        } else {
                            Text(item.detail)
                                .font(.system(size: 10.5, design: .monospaced))
                                .foregroundColor(isItemChecking ? cyan.opacity(0.72) : Color.white.opacity(0.66))
                                .lineLimit(1)
                                .truncationMode(.tail)
                        }
                    }
                }

                Spacer(minLength: 4)

                if item.status != .pass && item.status != .checking, let action = item.fixAction {
                    Button(action.buttonTitle) {
                        state.executeFix(action)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.mini)
                    .tint(item.status == .fail ? Color(red: 0.85, green: 0.28, blue: 0.28) : Color(red: 0.82, green: 0.56, blue: 0.12))
                    .disabled(state.isApplying)
                } else {
                    Text(item.status.label)
                        .font(.system(size: 10, weight: .bold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(item.status.color.opacity(0.16))
                        .foregroundColor(item.status.color)
                        .clipShape(Capsule())
                }
            }

            if item.status == .fail || item.status == .warn {
                HStack(alignment: .top, spacing: 5) {
                    Image(systemName: "lightbulb.fill")
                        .font(.system(size: 10))
                        .foregroundColor(item.status.color)
                        .padding(.top, 2)
                    Text(item.guidance)
                        .font(.system(size: 10.8))
                        .foregroundColor(Color.white.opacity(0.84))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(item.status.color.opacity(0.10))
                .cornerRadius(7)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBg)
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(item.status == .fail ? CheckStatus.fail.color.opacity(0.45) :
                        (item.status == .warn ? CheckStatus.warn.color.opacity(0.35) :
                        (isItemChecking ? cyan.opacity(0.28) : borderSubtle)),
                        lineWidth: 1)
        )
        .cornerRadius(10)
    }

    // MARK: - Bottom Status Banner with Glowing Clickable X Badge
    private var bottomStatusBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: state.bannerIsError ? "exclamationmark.circle.fill" : "checkmark.circle.fill")
                .foregroundColor(state.bannerIsError ? CheckStatus.fail.color : CheckStatus.pass.color)
            Text(state.statusBanner)
                .font(.system(size: 12))
                .foregroundColor(.white.opacity(0.88))
                .lineLimit(1)
            Spacer()

            Text("v1.5")
                .font(.system(size: 11, design: .monospaced))
                .foregroundColor(.secondary)

            Button(action: { state.openURL("https://x.com/hey_matcha404") }) {
                HStack(spacing: 6) {
                    Text("𝕏")
                        .font(.system(size: 12.5, weight: .heavy))
                        .foregroundColor(.white)
                    Text("抹茶拿铁")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(.white)
                    Text("@hey_matcha404")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundColor(Color(red: 0.49, green: 0.88, blue: 1.0))
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(emerald)
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 4)
                .background(
                    LinearGradient(
                        colors: [
                            cyan.opacity(hoverXBadge ? 0.34 : 0.20),
                            Color(red: 0.51, green: 0.55, blue: 0.97).opacity(hoverXBadge ? 0.34 : 0.20)
                        ],
                        startPoint: .leading, endPoint: .trailing
                    )
                )
                .overlay(
                    Capsule()
                        .stroke(
                            LinearGradient(colors: [cyan.opacity(0.9), emerald.opacity(0.85)], startPoint: .leading, endPoint: .trailing),
                            lineWidth: 1.2
                        )
                )
                .clipShape(Capsule())
                .shadow(color: cyan.opacity(hoverXBadge ? 0.55 : 0.28), radius: hoverXBadge ? 8 : 5)
            }
            .buttonStyle(.plain)
            .onHover { hovering in
                hoverXBadge = hovering
                if hovering { NSCursor.pointingHand.push() } else { NSCursor.pop() }
            }
            .help("点击打开抹茶拿铁的 X 主页 (https://x.com/hey_matcha404)")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 7)
        .background(sidebarBg)
    }

    // MARK: - Helpers
    private func containsIPv4(_ text: String) -> Bool {
        SystemEngine.regexMatch(#"\b\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}\b"#, in: text)
    }

    private func scoreMetricBox(title: String, value: String, sub: String, good: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(.secondary)
            Text(value)
                .font(.system(size: 14, weight: .bold, design: .monospaced))
                .foregroundColor(good ? emerald : CheckStatus.warn.color)
            Text(sub)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(good ? emerald.opacity(0.85) : CheckStatus.warn.color)
                .lineLimit(1)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.black.opacity(0.28))
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(good ? emerald.opacity(0.25) : CheckStatus.warn.color.opacity(0.35), lineWidth: 1))
        .cornerRadius(9)
    }

    private func metaCell(_ key: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(key)
                .font(.system(size: 10))
                .foregroundColor(.secondary)
            Text(value)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundColor(Color.white.opacity(0.92))
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.035))
        .cornerRadius(7)
    }

    private func spoilerMetaCell(_ key: String, _ value: String, key revealKey: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(key)
                .font(.system(size: 10))
                .foregroundColor(.secondary)
            SpoilerValue(
                text: value,
                isRevealed: state.isRevealed(revealKey),
                font: .system(size: 11, weight: .semibold, design: .monospaced),
                color: Color.white.opacity(0.92),
                onTap: { state.toggleReveal(revealKey) }
            )
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.035))
        .cornerRadius(7)
    }

    private func summaryChip(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color.opacity(0.14))
            .foregroundColor(color)
            .clipShape(Capsule())
    }

    private func filterLabel(_ mode: AppState.FilterMode) -> String {
        switch mode {
        case .all: return "全部 (\(state.items.count))"
        case .issues: return "待处理 (\(state.failCount + state.warnCount))"
        case .passed: return "通过 (\(state.passCount))"
        }
    }

    private func labeledField<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundColor(.secondary)
            content()
        }
    }
}

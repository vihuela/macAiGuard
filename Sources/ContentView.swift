import SwiftUI
import AppKit

// MARK: - Apple Liquid Glass Surface Modifier (macOS 13–26 compatible)
struct LiquidGlassModifier: ViewModifier {
    var cornerRadius: CGFloat = 18
    var tint: Color = .white
    var tintOpacity: Double = 0.04
    var highlightOpacity: Double = 0.34
    var shadowRadius: CGFloat = 16

    func body(content: Content) -> some View {
        content
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(.ultraThinMaterial)
                    // Curved glass inner tint + top specular caustic sheen
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(
                            LinearGradient(
                                stops: [
                                    .init(color: Color.white.opacity(0.095), location: 0.0),
                                    .init(color: tint.opacity(tintOpacity + 0.03), location: 0.22),
                                    .init(color: Color.black.opacity(0.05), location: 0.78),
                                    .init(color: Color.black.opacity(0.14), location: 1.0)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
            )
            .overlay(
                // Fresnel specular rim refraction (Liquid Glass signature dual catchlight)
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            stops: [
                                .init(color: Color.white.opacity(highlightOpacity), location: 0.0),
                                .init(color: Color.white.opacity(highlightOpacity * 0.42), location: 0.24),
                                .init(color: Color.white.opacity(0.07), location: 0.65),
                                .init(color: Color.white.opacity(0.18), location: 1.0)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.9
                    )
            )
            .shadow(color: Color.black.opacity(0.26), radius: shadowRadius, x: 0, y: 8)
    }
}

// MARK: - Apple Liquid Glass Capsule Segmented Control
struct LiquidGlassSegmentedControl<T: Hashable & Identifiable>: View {
    let options: [T]
    @Binding var selection: T
    var compact: Bool = false
    let label: (T) -> String
    var onSelect: ((T) -> Void)? = nil
    @Namespace private var thumbNS

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options) { opt in
                let isSelected = (selection == opt)
                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                        selection = opt
                    }
                    onSelect?(opt)
                } label: {
                    Text(label(opt))
                        .font(.system(size: compact ? 11.5 : 12, weight: isSelected ? .semibold : .medium))
                        .foregroundColor(isSelected ? .white : .white.opacity(0.62))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, compact ? 4.5 : 6)
                        .padding(.horizontal, compact ? 8 : 10)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(.regularMaterial)
                                    .overlay(
                                        Capsule().fill(
                                            LinearGradient(
                                                colors: [Color.white.opacity(0.24), Color.white.opacity(0.08)],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                        )
                                    )
                                    .overlay(
                                        Capsule().strokeBorder(
                                            LinearGradient(
                                                colors: [Color.white.opacity(0.55), Color.white.opacity(0.12)],
                                                startPoint: .topLeading,
                                                endPoint: .bottomTrailing
                                            ),
                                            lineWidth: 0.85
                                        )
                                    )
                                    .shadow(color: Color.black.opacity(0.25), radius: 6, y: 2)
                                    .matchedGeometryEffect(id: "glassThumb", in: thumbNS)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(compact ? 2.5 : 3)
        .background(
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay(Capsule().fill(Color.black.opacity(0.20)))
        )
        .overlay(
            Capsule().strokeBorder(
                LinearGradient(
                    colors: [Color.white.opacity(0.22), Color.white.opacity(0.06), Color.white.opacity(0.14)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 0.75
            )
        )
    }
}

extension View {
    func liquidGlass(
        cornerRadius: CGFloat = 16,
        tint: Color = .white,
        tintOpacity: Double = 0.04,
        highlightOpacity: Double = 0.26,
        shadowRadius: CGFloat = 12
    ) -> some View {
        modifier(LiquidGlassModifier(
            cornerRadius: cornerRadius,
            tint: tint,
            tintOpacity: tintOpacity,
            highlightOpacity: highlightOpacity,
            shadowRadius: shadowRadius
        ))
    }
}

// MARK: - Subtle macOS Translucent Window Backdrop (NSVisualEffectView)
struct WindowGlassBackdrop: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

// MARK: - Telegram-Style Animated Particle Spoiler
struct SpoilerValue: View {
    let text: String
    let isRevealed: Bool
    var font: Font = .system(size: 11, weight: .medium, design: .monospaced)
    var color: Color = Color.primary.opacity(0.88)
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
                .opacity(isRevealed ? 1 : 0.25)

            TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: isRevealed)) { timeline in
                let t = timeline.date.timeIntervalSinceReferenceDate
                ZStack {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(.thinMaterial)
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color.white.opacity(isHovered ? 0.11 : 0.07))

                    Canvas { ctx, size in
                        guard size.width > 4 && size.height > 4 else { return }

                        let dt = t.truncatingRemainder(dividingBy: 3600.0)
                        let waveCycle = (dt * 0.42).truncatingRemainder(dividingBy: 1.8) - 0.4
                        let waveX = CGFloat(waveCycle) * size.width
                        let shimmerRect = CGRect(x: waveX - 24, y: 0, width: 48, height: size.height)
                        ctx.fill(
                            Path(shimmerRect),
                            with: .linearGradient(
                                Gradient(colors: [.clear, Color.white.opacity(0.16), .clear]),
                                startPoint: CGPoint(x: shimmerRect.minX, y: 0),
                                endPoint: CGPoint(x: shimmerRect.maxX, y: size.height)
                            )
                        )

                        let count = max(18, min(88, Int((size.width * size.height) / 34.0)))
                        for i in 0..<count {
                            let s1 = Double((i * 73 + 19) % 997) / 997.0
                            let s2 = Double((i * 151 + 43) % 991) / 991.0
                            let s3 = Double((i * 211 + 89) % 983) / 983.0
                            let s4 = Double((i * 307 + 131) % 977) / 977.0
                            let s5 = Double((i * 419 + 67) % 971) / 971.0
                            let vx = (s4 - 0.5) * 12.0
                            let vy = (s5 - 0.5) * 7.0
                            let phase = s3 * Double.pi * 2.0
                            let freq = 2.4 + s4 * 2.6

                            let rawX = (s1 * Double(size.width) + vx * dt).truncatingRemainder(dividingBy: Double(size.width))
                            let rawY = (s2 * Double(size.height) + vy * dt + sin(dt * 1.8 + phase) * 1.8).truncatingRemainder(dividingBy: Double(size.height))
                            let px = CGFloat(rawX < 0 ? rawX + Double(size.width) : rawX)
                            let py = CGFloat(rawY < 0 ? rawY + Double(size.height) : rawY)

                            let twinkle = 0.5 + 0.5 * sin(dt * freq + phase)
                            let alpha = 0.22 + 0.72 * twinkle
                            let radius = CGFloat(0.8 + 0.75 * twinkle)

                            let dotColor: Color = (i % 4 == 0)
                                ? Color.white.opacity(alpha)
                                : Color(red: 0.62, green: 0.86, blue: 1.0).opacity(alpha * 0.9)

                            let dotRect = CGRect(x: px - radius, y: py - radius, width: radius * 2, height: radius * 2)
                            ctx.fill(Path(ellipseIn: dotRect), with: .color(dotColor))
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(Color.white.opacity(isHovered ? 0.34 : 0.16), lineWidth: 0.7)
                )
            }
            .scaleEffect(isRevealed ? 1.04 : 1.0)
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
        .help(isRevealed ? "点击重新隐藏" : "隐私打码中 · 点击散开查看")
    }
}

// MARK: - Main Apple Liquid Glass View
struct ContentView: View {
    @StateObject private var state = AppState()
    @State private var hoverXBadge = false

    // Restrained Apple HIG semantic palette
    private let appleBlue = Color(red: 0.04, green: 0.52, blue: 1.0)      // #0A84FF
    private let appleCyan = Color(red: 0.39, green: 0.82, blue: 1.0)      // #64D2FF
    private let appleGreen = Color(red: 0.19, green: 0.82, blue: 0.35)    // #30D158
    private let appleRed = Color(red: 1.0, green: 0.27, blue: 0.23)       // #FF453A
    private let appleOrange = Color(red: 1.0, green: 0.62, blue: 0.04)    // #FF9F0A

    // Balanced 11 + 11 two-column 4-card Bento quad (5+6 left, 7+4 right)
    private let leftColumnCategories: [CheckCategory] = [.clashBoost, .claudeOnly]
    private let rightColumnCategories: [CheckCategory] = [.commonAI, .others]
    private let iproyalInviteURL = "https://iproyal.cn/?r=1895724"

    var body: some View {
        ZStack {
            // Atmospheric Apple Liquid Glass backdrop
            WindowGlassBackdrop()
                .ignoresSafeArea()
            ambientLightingLayer
                .ignoresSafeArea()

            VStack(spacing: 0) {
                topGlassToolbar

                HStack(alignment: .top, spacing: 14) {
                    leftGlassInspector
                        .frame(width: 348)

                    rightGlassBentoPane
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 10)

                bottomGlassFooter
            }
        }
        .preferredColorScheme(.dark)
        .frame(minWidth: 1180, minHeight: 770)
        .onAppear {
            state.bootstrap()
        }
    }

    // Subtle luminous Apple Liquid Glass backdrop so desktop wallpaper & ambient light refract softly
    private var ambientLightingLayer: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.055, green: 0.075, blue: 0.125).opacity(0.66),
                    Color(red: 0.035, green: 0.045, blue: 0.078).opacity(0.74)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [appleBlue.opacity(0.24), .clear],
                center: .init(x: 0.14, y: 0.08),
                startRadius: 20,
                endRadius: 560
            )
            RadialGradient(
                colors: [appleCyan.opacity(0.15), .clear],
                center: .init(x: 0.84, y: 0.12),
                startRadius: 10,
                endRadius: 500
            )
            RadialGradient(
                colors: [Color(red: 0.38, green: 0.34, blue: 0.94).opacity(0.16), .clear],
                center: .init(x: 0.72, y: 0.88),
                startRadius: 20,
                endRadius: 540
            )
        }
    }

    // MARK: - Top Glass Toolbar (Clean Apple Unified Header)
    private var topGlassToolbar: some View {
        HStack(spacing: 12) {
            // App Mark
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(.thinMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(
                                LinearGradient(colors: [Color.white.opacity(0.38), Color.white.opacity(0.08)], startPoint: .topLeading, endPoint: .bottomTrailing),
                                lineWidth: 0.8
                            )
                    )
                Image(systemName: "shield.checkered")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(LinearGradient(colors: [appleCyan, appleBlue], startPoint: .top, endPoint: .bottom))
            }
            .frame(width: 34, height: 34)

            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 7) {
                    Text("AI Hydra Guard")
                        .font(.system(size: 15.5, weight: .semibold))
                        .foregroundColor(.white)
                    Text("AI 九头蛇守卫")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.white.opacity(0.55))
                }
                Text(state.isPlain ? "给 GPT / Gemini / Claude 接上专属美国宽带，防降智、防封号" : "GPT · Gemini · Claude 独享住宅专线与防封巡检")
                    .font(.system(size: 11))
                    .foregroundColor(.white.opacity(0.48))
            }

            Spacer()

            // Health Status Capsule (calm green or clear red)
            if !state.items.isEmpty {
                let allGood = state.failCount == 0 && state.warnCount == 0 && !state.isScanning
                HStack(spacing: 6) {
                    if state.isScanning {
                        ProgressView().controlSize(.mini)
                        Text(state.isPlain ? "检查中 \(state.scanCompletedCount)/\(state.scanTotalCount)" : "自检中 \(state.scanCompletedCount)/\(state.scanTotalCount)")
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                            .foregroundColor(appleCyan)
                    } else {
                        Circle()
                            .fill(allGood ? appleGreen : (state.failCount > 0 ? appleRed : appleOrange))
                            .frame(width: 7.5, height: 7.5)
                        Text(
                            allGood
                                ? (state.isPlain ? "\(state.items.count) 项全部安全" : "\(state.passCount)/\(state.items.count) 全部正常")
                                : (state.isPlain ? "\(state.failCount + state.warnCount) 项需处理" : "\(state.passCount)/\(state.items.count) 通过 · \(state.failCount) 项待修")
                        )
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.white.opacity(0.90))
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.16), lineWidth: 0.75))
            }

            // Plain-Language (Default) / Pro Mode Switcher
            LiquidGlassSegmentedControl(
                options: DisplayMode.allCases,
                selection: $state.displayMode,
                compact: true,
                label: { $0.rawValue },
                onSelect: { mode in state.setDisplayMode(mode) }
            )
            .frame(width: 126)
            .help("默认大白话模式，通俗易懂；切到专业模式可查看全部网络与脚本底层参数")

            // Privacy Spoiler Toggle Pill
            Button(action: {
                withAnimation(.easeInOut(duration: 0.16)) { state.toggleGlobalPrivacy() }
            }) {
                HStack(spacing: 5) {
                    Image(systemName: state.privacyMode ? "eye.slash" : "eye")
                        .font(.system(size: 11.5, weight: .medium))
                    Text(state.privacyMode ? (state.isPlain ? "截图防泄密" : "隐私打码") : (state.isPlain ? "已显明文" : "明文显示"))
                        .font(.system(size: 12, weight: .medium))
                }
                .foregroundColor(state.privacyMode ? .white.opacity(0.88) : appleOrange)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(Color.white.opacity(state.privacyMode ? 0.18 : 0.35), lineWidth: 0.75))
            }
            .buttonStyle(.plain)
            .help("默认打码隐藏 IP 与账号方便截图，点击单项也可临时查看")

            // Primary Scan Button (Apple Glass Blue)
            Button(action: {
                state.runFullScan()
                state.refreshRuleSetStatus()
                if !state.config.server.isEmpty { state.refreshIPPurity() }
            }) {
                HStack(spacing: 5) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 11.5, weight: .semibold))
                    Text(state.isPlain ? "再查一遍" : "重新自检")
                        .font(.system(size: 12, weight: .semibold))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    Capsule().fill(
                        LinearGradient(colors: [appleBlue, appleBlue.opacity(0.82)], startPoint: .top, endPoint: .bottom)
                    )
                )
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.28), lineWidth: 0.75))
                .shadow(color: appleBlue.opacity(0.32), radius: 6, y: 2)
            }
            .buttonStyle(.plain)
            .disabled(state.isScanning || state.isApplying)

            if !state.backups.isEmpty {
                Button(action: { state.restoreBackup() }) {
                    Image(systemName: "arrow.uturn.backward")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.white.opacity(0.82))
                        .padding(7)
                        .background(.ultraThinMaterial, in: Circle())
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.16), lineWidth: 0.75))
                }
                .buttonStyle(.plain)
                .disabled(state.isApplying)
                .help("还原最近一次配置备份（\(state.backups.first ?? "")）")
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 14)
        .padding(.bottom, 8)
    }

    // MARK: - Left Liquid Glass Inspector
    private var leftGlassInspector: some View {
        VStack(spacing: 12) {
            // Apple Liquid Glass Capsule Switcher (blank Mac puts Setup on the left; configured Mac puts Overview on the left)
            LiquidGlassSegmentedControl(
                options: state.orderedSidebarTabs,
                selection: $state.sidebarTab,
                label: { tab in
                    if state.isPlain {
                        return tab == .overview ? "安全状态" : "填写 / 改专线"
                    }
                    return tab.rawValue
                }
            )

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 12) {
                    if state.sidebarTab == .overview {
                        overviewTabContent
                    } else {
                        setupTabContent
                    }
                }
                .padding(.bottom, 4)
            }
        }
    }

    // MARK: - Tab 1: Overview (3 Serene Liquid Glass Cards, Zero Scrolling!)
    @ViewBuilder
    private var overviewTabContent: some View {
        if state.config.server.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Label(state.isPlain ? "还没填入美国专属宽带" : "尚未配置静态住宅代理", systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundColor(appleOrange)
                Text(state.isPlain ? "点下方按钮，把你买到的美国静态住宅专线整行粘贴进去，就能一键自动配好防封环境。" : "切到「首次 / 修改配置」粘贴你购买的静态住宅代理（HOST:PORT:USER:PASS），一键完成防封部署。")
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.68))
                    .fixedSize(horizontal: false, vertical: true)
                Button(action: { state.sidebarTab = .setup }) {
                    Text(state.isPlain ? "去填写专属宽带" : "前往首次配置向导")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(appleBlue))
                }
                .buttonStyle(.plain)
            }
            .padding(16)
            .liquidGlass(cornerRadius: 16, tint: appleOrange, tintOpacity: 0.06)
        } else {
            ipPurityGlassCard
            aiRulesetGlassCard
            localSummaryGlassCard
        }
    }

    // Card 1: Apple-Style IP Purity Multi-Source Card (Hairline dividers, zero nested clutter!)
    private var ipPurityGlassCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header
            HStack {
                Text(state.isPlain ? "专属宽带体检" : "IP 纯净度体检")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(.white.opacity(0.65))
                Spacer()
                Button(action: { state.refreshIPPurity() }) {
                    if state.isLoadingIP {
                        ProgressView().controlSize(.mini)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(.white.opacity(0.60))
                    }
                }
                .buttonStyle(.plain)
                .disabled(state.isLoadingIP)
                .help(state.isPlain ? "重新检测这条专线干不干净" : "重新测算多源 IP 纯净度")
            }

            if let r = state.ipReport {
                // Hero Grade + Masked IP
                HStack(alignment: .center, spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(r.gradeColor.opacity(0.14))
                            .overlay(
                                Circle().strokeBorder(
                                    LinearGradient(colors: [r.gradeColor.opacity(0.85), r.gradeColor.opacity(0.25)], startPoint: .top, endPoint: .bottom),
                                    lineWidth: 2
                                )
                            )
                        VStack(spacing: -1) {
                            Text(r.grade)
                                .font(.system(size: 23, weight: .bold, design: .rounded))
                                .foregroundColor(r.gradeColor)
                            Text("\(r.purityScore)")
                                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                .foregroundColor(.white.opacity(0.75))
                        }
                    }
                    .frame(width: 56, height: 56)

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            SpoilerValue(
                                text: r.ip,
                                isRevealed: state.isRevealed("hero_ip"),
                                font: .system(size: 15, weight: .semibold, design: .monospaced),
                                color: .white,
                                onTap: { state.toggleReveal("hero_ip") }
                            )
                            Button(action: { state.copyText(r.ip, label: state.isPlain ? "专属宽带地址" : "静态住宅 IP") }) {
                                Image(systemName: "doc.on.doc")
                                    .font(.system(size: 11))
                                    .foregroundColor(.white.opacity(0.45))
                            }
                            .buttonStyle(.plain)
                            .help(state.isPlain ? "复制地址" : "复制 IP")
                        }
                        Text(PlainCopy.gradeLabel(r, mode: state.displayMode))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(r.gradeColor)
                        Text("\(r.city), \(r.regionName) · \(r.countryCode)")
                            .font(.system(size: 11))
                            .foregroundColor(.white.opacity(0.52))
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }

                // Quiet 3-Column Metrics separated by vertical hairlines (Apple HIG style)
                HStack(spacing: 0) {
                    cleanMetricCol(
                        title: state.isPlain ? "风控打分" : "欺诈评分",
                        value: r.scamalyticsScore.map { "\($0)" } ?? "--",
                        unit: "/100",
                        sub: state.isPlain
                            ? ((r.scamalyticsScore ?? 0) <= 15 ? "很安全" : "有风险")
                            : (r.scamalyticsRisk == "low" ? "低风险" : (r.scamalyticsRisk ?? "—")),
                        good: (r.scamalyticsScore ?? 0) <= 15
                    )
                    Rectangle().fill(Color.white.opacity(0.08)).frame(width: 0.75, height: 34)
                    cleanMetricCol(
                        title: state.isPlain ? "像代理吗" : "代理风险",
                        value: r.proxyCheckRisk.map { "\($0)" } ?? "--",
                        unit: "/100",
                        sub: state.isPlain
                            ? (r.proxyCheckProxy ? "像代理" : "很干净")
                            : (r.proxyCheckProxy ? "标记代理" : "无代理"),
                        good: !r.proxyCheckProxy && (r.proxyCheckRisk ?? 0) <= 15
                    )
                    Rectangle().fill(Color.white.opacity(0.08)).frame(width: 0.75, height: 34)
                    cleanMetricCol(
                        title: state.isPlain ? "宽带身份" : "属性核验",
                        value: r.hosting ? "机房" : (state.isPlain ? "真实宽带" : "原生"),
                        unit: "",
                        sub: state.isPlain
                            ? (r.hosting ? "容易降智" : "非机房")
                            : (r.ipApiProxy ? "Proxy" : "非机房ISP"),
                        good: !r.hosting && !r.ipApiProxy
                    )
                }
                .padding(.vertical, 8)
                .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 11, style: .continuous))

                // Plain Mode omits cryptic CIDR / ASN / rDNS / cross-source tech rows!
                VStack(spacing: 7) {
                    if state.isPlain {
                        glassInfoRow("所在位置", "\(r.countryCode == "US" ? "美国" : r.country) · \(r.city)")
                        hairline
                        glassInfoRow("电脑对齐时间", PlainCopy.friendlyTimezone(r.timezone))
                        hairline
                        glassInfoRow("宽带运营商", r.isp.isEmpty ? "—" : r.isp)
                        hairline
                        glassInfoRow("纯净度结论", r.isCleanResidential ? "通过多平台交叉核验，适合主力 AI" : "存在机房或风控特征，建议更换", accent: r.isCleanResidential ? appleGreen.opacity(0.92) : appleOrange)
                    } else {
                        glassSpoilerRow("IP 范围 (CIDR)", r.cidrRange.isEmpty ? "—" : r.cidrRange, key: "cidr_range")
                        hairline
                        glassInfoRow("时区对齐", r.timezone)
                        hairline
                        glassInfoRow("ASN 自治系统", r.asn.isEmpty ? "—" : r.asn)
                        hairline
                        glassInfoRow("ISP / 组织", [r.isp, r.org].filter { !$0.isEmpty }.joined(separator: " · "))
                        hairline
                        glassInfoRow("同段异常 / rDNS", "\(r.devicesOnIP ?? 0)/\(r.devicesOnSubnet ?? 0) · \(r.rdns.isEmpty ? "无 PTR" : r.rdns)")
                        hairline
                        glassInfoRow("多源交叉", "ip-api \(r.ipApiLocation) · ProxyCheck \(r.proxyCheckLocation)", accent: appleGreen.opacity(0.9))
                    }
                }
            } else {
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    Text(state.isPlain ? "正在检测你的美国专属宽带干不干净..." : "正在测算多源 IP 纯净度与欺诈评分...")
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.60))
                }
                .padding(.vertical, 20)
            }
        }
        .padding(16)
        .liquidGlass(cornerRadius: 18, tint: appleCyan, tintOpacity: 0.035, highlightOpacity: 0.28)
    }

    // Card 2: MetaCubeX AI Ruleset Freshness Card (Unified Liquid Glass)
    private var aiRulesetGlassCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(state.isPlain ? "AI 官网名单自动更新" : "AI 域名规则集 · MetaCubeX")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(.white.opacity(0.65))
                Spacer()
                if state.isCheckingRules {
                    ProgressView().controlSize(.mini)
                } else if let ov = state.ruleOverview {
                    if ov.allUpToDate {
                        HStack(spacing: 4) {
                            Circle().fill(appleGreen).frame(width: 6, height: 6)
                            Text("已是最新")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(appleGreen)
                        }
                    } else if ov.hasUpdate {
                        Button("立即更新") { state.syncRuleSetsNow() }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.mini)
                            .tint(appleOrange)
                            .disabled(state.isApplying)
                    } else {
                        Text(state.isPlain ? "已保存" : "本地缓存")
                            .font(.system(size: 11))
                            .foregroundColor(.white.opacity(0.55))
                    }
                }
                Button(action: { state.refreshRuleSetStatus() }) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.52))
                }
                .buttonStyle(.plain)
                .disabled(state.isCheckingRules)
            }

            if let ov = state.ruleOverview {
                HStack(spacing: 0) {
                    ForEach(Array(ov.entries.enumerated()), id: \.element.id) { idx, entry in
                        if idx > 0 {
                            Rectangle().fill(Color.white.opacity(0.08)).frame(width: 0.75, height: 32)
                        }
                        cleanRuleColumn(entry)
                    }
                }
                .padding(.vertical, 6)
                .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 11, style: .continuous))

                HStack {
                    Text(state.isPlain ? "每天自动同步最新名单 · \(ov.checkedAt) 已核对" : "24h 自动同步 · 校验于 \(ov.checkedAt)")
                        .font(.system(size: 10.5))
                        .foregroundColor(.white.opacity(0.45))
                    Spacer()
                    Button(state.isPlain ? "手动更新" : "强制同步") { state.syncRuleSetsNow() }
                        .buttonStyle(.plain)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(appleCyan.opacity(0.85))
                        .disabled(state.isApplying)
                }
            } else {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.mini)
                    Text(state.isPlain ? "正在检查 AI 官网名单是不是最新..." : "正在与 GitHub 比对最新规则集...")
                        .font(.system(size: 11.5))
                        .foregroundColor(.white.opacity(0.55))
                }
            }
        }
        .padding(14)
        .liquidGlass(cornerRadius: 16, tint: .white, tintOpacity: 0.03, highlightOpacity: 0.22)
    }

    // Card 3: Local Wiring Summary (Ultra-Minimal Liquid Glass)
    private var localSummaryGlassCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(state.isPlain ? "当前保护概况" : "本机链路摘要")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(.white.opacity(0.65))
                Spacer()
                Button(action: { state.sidebarTab = .setup }) {
                    HStack(spacing: 3) {
                        Text(state.isPlain ? "修改专线" : "修改配置")
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .semibold))
                    }
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(appleCyan)
                }
                .buttonStyle(.plain)
            }

            let safeClaudePath = state.config.realClaudePath.replacingOccurrences(of: SystemEngine.homeDir, with: "~")
            VStack(spacing: 6) {
                if state.isPlain {
                    glassInfoRow("专线通道", "已加密接通（稳定防断线）", accent: appleGreen.opacity(0.9))
                    hairline
                    glassInfoRow("当前网络", "\(state.config.activeNetworkService)（防定位泄露已开启）")
                    hairline
                    glassInfoRow("断网保护", "专线异常自动拦截，绝不乱串线")
                } else {
                    glassInfoRow("出口协议", "SOCKS5 :\(state.config.port)  →  Clash :\(state.config.clashPort)")
                    hairline
                    glassInfoRow("活跃网卡", "\(state.config.activeNetworkService)（IPv6 已禁）")
                    hairline
                    glassInfoRow("Claude CLI", safeClaudePath)
                }
            }
        }
        .padding(14)
        .liquidGlass(cornerRadius: 16, tint: .white, tintOpacity: 0.03, highlightOpacity: 0.20)
    }

    // MARK: - Tab 2: Setup / Edit Config (Clean Apple Forms)
    @ViewBuilder
    private var setupTabContent: some View {
        // Card 0 (Top of Setup Tab): IPRoyal Invite Link & Concise 4-Step Purchase Guide
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Image(systemName: "cart.fill")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(appleCyan)
                Text(state.isPlain ? "还没买专属宽带？去 IPRoyal 购买" : "获取美国静态住宅 IP（IPRoyal）")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(.white.opacity(0.90))
                Spacer()
                Text("约 $4/月")
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .foregroundColor(appleGreen.opacity(0.92))
            }

            HStack(spacing: 6) {
                Button(action: { state.openURL(iproyalInviteURL) }) {
                    HStack(spacing: 5) {
                        Text(state.isPlain ? "前往 IPRoyal 购买（邀请链接）" : "打开 IPRoyal 邀请通道")
                            .font(.system(size: 12, weight: .semibold))
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6.5)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(LinearGradient(colors: [appleBlue, appleCyan.opacity(0.85)], startPoint: .leading, endPoint: .trailing))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.28), lineWidth: 0.75)
                    )
                }
                .buttonStyle(.plain)
                .help(iproyalInviteURL)

                Button(action: { state.copyText(iproyalInviteURL, label: "IPRoyal 邀请链接") }) {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(.white.opacity(0.82))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 7)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Color.white.opacity(0.18), lineWidth: 0.75))
                }
                .buttonStyle(.plain)
                .help("复制邀请链接：\(iproyalInviteURL)")
            }

            VStack(alignment: .leading, spacing: 3.5) {
                Text("1. 注册登录后，左侧点「代理 → ISP」→「创建新的订单」")
                Text("2. 选「专属代理」+「30 Days+」，数量改回「1 代理服务器」（默认勾 5 个）")
                Text("3. 点「添加国家」选「美国 (US)」下单付款")
                Text("4. 回到「ISP」把协议改为「SOCKS5」（端口变 12324），点「复制代理」粘到下方")
            }
            .font(.system(size: 10.6))
            .foregroundColor(.white.opacity(0.68))
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .liquidGlass(cornerRadius: 16, tint: appleCyan, tintOpacity: 0.05, highlightOpacity: 0.30)

        VStack(alignment: .leading, spacing: 8) {
            Text(state.isPlain ? "一整行快速填入" : "快捷粘贴解析")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundColor(.white.opacity(0.70))

            HStack(spacing: 6) {
                TextField(state.isPlain ? "把买到的那串专线信息直接粘这里" : "粘贴 HOST:PORT:USER:PASS", text: $state.quickPasteLine)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 12, design: .monospaced))
                Button(state.isPlain ? "自动填" : "解析") { state.parseQuickPaste() }
                    .buttonStyle(.bordered)
                    .disabled(state.quickPasteLine.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            Text(state.isPlain ? "买好美国静态住宅专线后整行粘进来就行，端口填错会自动帮你改对。" : "支持一键拆解；误粘 12323(HTTP) 自动校正为 12324(SOCKS5)。")
                .font(.system(size: 11))
                .foregroundColor(.white.opacity(0.48))
        }
        .padding(14)
        .liquidGlass(cornerRadius: 16)

        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(state.isPlain ? "美国专属宽带信息" : "静态住宅代理参数")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(.white.opacity(0.70))
                Spacer()
                if state.config.isISPComplete {
                    HStack(spacing: 4) {
                        Circle().fill(appleGreen).frame(width: 6, height: 6)
                        Text("已就绪")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(appleGreen)
                    }
                }
            }

            labeledField(state.isPlain ? "专属美国地址 (IP)" : "静态住宅 IP") {
                HStack(spacing: 6) {
                    if state.privacyMode && !state.isRevealed("setup_ip") && !state.config.server.isEmpty {
                        SpoilerValue(
                            text: state.config.server,
                            isRevealed: false,
                            font: .system(size: 12.5, design: .monospaced),
                            onTap: { state.toggleReveal("setup_ip") }
                        )
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 6))
                    } else {
                        TextField("例如 203.0.113.10", text: $state.config.server)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 12.5, design: .monospaced))
                    }
                    Button(state.isPlain ? "测干净度" : "测纯净度") { state.refreshIPPurity() }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                }
            }

            HStack(spacing: 8) {
                labeledField(state.isPlain ? "连接端口" : "SOCKS5 端口") {
                    TextField("12324", text: $state.config.port)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 12.5, design: .monospaced))
                }
                .frame(width: 102)

                labeledField(state.isPlain ? "所在时区（自动填）" : "时区（自动对齐）") {
                    TextField("America/Los_Angeles", text: $state.config.timezone)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 12, design: .monospaced))
                }
            }

            if state.config.port.trimmingCharacters(in: .whitespaces) == "12323" {
                Text(state.isPlain ? "⚠️ 提醒：12323 端口连 Claude/Gemini 会频繁断线，请改成 12324" : "⚠️ 警告：IPRoyal 12323(HTTP) 连 Claude/Gemini 会中断，请改为 12324(SOCKS5)")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(appleRed)
            }

            labeledField(state.isPlain ? "专线账号" : "代理用户名") {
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
                    .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 6))
                } else {
                    TextField(state.isPlain ? "输入专线账号" : "输入代理用户名", text: $state.config.username)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 12.5, design: .monospaced))
                }
            }

            labeledField(state.isPlain ? "专线密码" : "代理密码") {
                HStack(spacing: 6) {
                    if state.showPassword {
                        TextField(state.isPlain ? "输入专线密码" : "输入代理密码", text: $state.config.password)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 12.5, design: .monospaced))
                    } else {
                        SecureField(state.isPlain ? "输入专线密码" : "输入代理密码", text: $state.config.password)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 12.5, design: .monospaced))
                    }
                    Button(action: { state.showPassword.toggle() }) {
                        Image(systemName: state.showPassword ? "eye.slash" : "eye")
                            .foregroundColor(.white.opacity(0.55))
                    }
                    .buttonStyle(.plain)
                }
            }

            if !state.isPlain {
                DisclosureGroup("高级本机路径（已自动识别）", isExpanded: $state.showAdvanced) {
                    VStack(alignment: .leading, spacing: 8) {
                        labeledField("Clash 端口") {
                            TextField("7897", text: $state.config.clashPort)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(size: 12, design: .monospaced))
                        }
                        labeledField("真实 Claude 路径") {
                            TextField("/opt/homebrew/bin/claude", text: $state.config.realClaudePath)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(size: 11.5, design: .monospaced))
                        }
                        labeledField("活跃网卡") {
                            TextField("Wi-Fi", text: $state.config.activeNetworkService)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(size: 12))
                        }
                    }
                    .padding(.top, 6)
                }
                .font(.system(size: 12))
                .foregroundColor(.white.opacity(0.65))
            }

            Button(action: { state.applyAll() }) {
                HStack(spacing: 6) {
                    if state.isApplying {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: "bolt.shield.fill")
                    }
                    Text(state.isApplying
                         ? (state.isPlain ? "正在自动配置并检查..." : "正在部署配置并自检...")
                         : (state.isPlain ? "一键配好并帮我检查" : "一键应用全部配置并自检"))
                        .font(.system(size: 13, weight: .semibold))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(LinearGradient(colors: [appleBlue, Color(red: 0.06, green: 0.62, blue: 0.55)], startPoint: .leading, endPoint: .trailing))
                )
            }
            .buttonStyle(.plain)
            .disabled(state.isApplying || !state.config.isISPComplete || state.config.port.trimmingCharacters(in: .whitespaces) == "12323")
            .opacity((state.isApplying || !state.config.isISPComplete || state.config.port.trimmingCharacters(in: .whitespaces) == "12323") ? 0.45 : 1)

            Text(state.isPlain ? "修改前会自动留一份备份，随时可以点右上角撤销。" : "写入前自动备份至 ~/.ai-hydra-guard-backups/，随时可还原。")
                .font(.system(size: 10.5))
                .foregroundColor(.white.opacity(0.45))
        }
        .padding(14)
        .liquidGlass(cornerRadius: 16)

        // Manual Isolation & 4 Red Lines (lives cleanly in Setup tab)
        VStack(alignment: .leading, spacing: 8) {
            Label(state.isPlain ? "还有 2 步要自己点 + 4 条避坑提醒" : "手动隔离 2 步与四条红线", systemImage: "hand.raised.fill")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundColor(appleOrange)

            if state.isPlain {
                VStack(alignment: .leading, spacing: 4) {
                    Text("1. 单独用指纹浏览器（如 RoxyBrowser）登 Claude：代理填本地 127.0.0.1:\(state.config.clashPort)，把时区改成美国时间，关掉定位。")
                    Text("2. 首次在终端登录 Claude：别在平时用的 Chrome 里点登录！复制下面这行跑完，把弹出的网址粘进指纹浏览器点同意：")
                }
                .font(.system(size: 11))
                .foregroundColor(.white.opacity(0.68))
                .fixedSize(horizontal: false, vertical: true)
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    Text("1. RoxyBrowser：代理填 SOCKS5 127.0.0.1:\(state.config.clashPort)，时区自定义 \(state.config.timezone)，禁定位与 WebRTC。")
                    Text("2. 首次 CLI 授权：绝不在主力 Chrome 授权！终端跑下方命令，把链接粘进 RoxyBrowser 点 Authorize：")
                }
                .font(.system(size: 11))
                .foregroundColor(.white.opacity(0.68))
                .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                Text("BROWSER=echo claude auth login --claudeai")
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundColor(appleCyan)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer()
                Button("复制") { state.copyText("BROWSER=echo claude auth login --claudeai", label: state.isPlain ? "登录命令" : "OAuth 桥接命令") }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
            }
            .padding(7)
            .background(Color.black.opacity(0.28), in: RoundedRectangle(cornerRadius: 8))

            hairline

            VStack(alignment: .leading, spacing: 3) {
                if state.isPlain {
                    Text("• 代理软件顶部永远保持「规则模式」，切地区只切普通节点")
                    Text("• 端口严禁改成 12323（会导致 AI 频繁断线）")
                    Text("• 别乱点领取官方白送的免费试用额度")
                    Text("• 日常 Chrome 别登 Claude，也别用同一条专线帮别人注册")
                } else {
                    Text("• Clash 顶部永远保持「规则模式」，切地区只改 Proxies")
                    Text("• 住宅出口严禁切 IPRoyal HTTP 12323")
                    Text("• 别乱领 Claude 官方送的免费额度（「鸡蛋」）")
                    Text("• 主力 Chrome 永不登录 Claude，绝不共 IP 帮他人注册")
                }
            }
            .font(.system(size: 10.8))
            .foregroundColor(.white.opacity(0.64))
        }
        .padding(14)
        .liquidGlass(cornerRadius: 16, tint: appleOrange, tintOpacity: 0.04, highlightOpacity: 0.22)
    }

    // MARK: - Right Pane: Balanced 6-Card Liquid Glass Bento Grid (11 items left + 11 items right!)
    private var rightGlassBentoPane: some View {
        VStack(spacing: 10) {
            // Clean Minimal Filter Bar
            HStack(spacing: 10) {
                Text(state.isPlain ? "安全体检清单" : "全链路巡检")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white.opacity(0.92))

                if state.isScanning {
                    HStack(spacing: 8) {
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.10)).frame(width: 110, height: 4.5)
                            Capsule()
                                .fill(LinearGradient(colors: [appleCyan, appleGreen], startPoint: .leading, endPoint: .trailing))
                                .frame(width: max(8, 110 * state.scanProgress), height: 4.5)
                                .animation(.easeOut(duration: 0.18), value: state.scanProgress)
                        }
                        Text("\(Int(state.scanProgress * 100))%")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundColor(appleCyan)
                    }
                }

                Spacer()

                LiquidGlassSegmentedControl(
                    options: AppState.FilterMode.allCases,
                    selection: $state.filterMode,
                    label: { filterLabel($0) }
                )
                .frame(width: 268)
            }
            .padding(.horizontal, 4)

            // 6 Serene Grouped Liquid Glass Cards in 2 Symmetrical Columns
            ScrollView(showsIndicators: false) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(spacing: 12) {
                        ForEach(leftColumnCategories) { cat in
                            let catItems = state.filteredItems.filter { $0.category == cat }
                            if !catItems.isEmpty {
                                groupedGlassCategoryCard(cat, items: catItems)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)

                    VStack(spacing: 12) {
                        ForEach(rightColumnCategories) { cat in
                            let catItems = state.filteredItems.filter { $0.category == cat }
                            if !catItems.isEmpty {
                                groupedGlassCategoryCard(cat, items: catItems)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                .padding(.bottom, 6)

                if state.filteredItems.isEmpty && !state.isScanning {
                    VStack(spacing: 8) {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 34))
                            .foregroundColor(appleGreen)
                        Text(state.filterMode == .issues ? "全部通过，当前没有任何待处理项" : "暂无检查结果")
                            .font(.system(size: 13.5, weight: .medium))
                            .foregroundColor(.white.opacity(0.65))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 90)
                }
            }
        }
    }

    // Unified Apple Settings-Style Liquid Glass Card for each Category
    private func groupedGlassCategoryCard(_ category: CheckCategory, items: [CheckItem]) -> some View {
        let total = items.count
        let doneCount = items.filter { $0.status != .checking }.count
        let passedInCat = items.filter { $0.status == .pass }.count
        let failedInCat = items.filter { $0.status == .fail }.count
        let isCatChecking = doneCount < total
        let isActiveCat = state.activeScanCategory == category
        let catProgress = total > 0 ? Double(doneCount) / Double(total) : 0

        let cardTint: Color = failedInCat > 0 ? appleRed : (isActiveCat ? appleCyan : .white)
        let cardTintOpacity: Double = failedInCat > 0 ? 0.045 : (isActiveCat ? 0.04 : 0.028)

        return VStack(alignment: .leading, spacing: 0) {
            // Module Header
            HStack(spacing: 7) {
                Image(systemName: category.icon)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(isActiveCat ? appleCyan : .white.opacity(0.62))
                Text(PlainCopy.categoryTitle(category, mode: state.displayMode))
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(.white.opacity(0.90))
                Spacer()

                if isCatChecking {
                    HStack(spacing: 6) {
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.10)).frame(width: 52, height: 4)
                            Capsule()
                                .fill(LinearGradient(colors: [appleCyan, appleGreen], startPoint: .leading, endPoint: .trailing))
                                .frame(width: max(isActiveCat ? 8 : 0, 52 * catProgress), height: 4)
                                .animation(.easeOut(duration: 0.16), value: doneCount)
                        }
                        if isActiveCat {
                            ProgressView().controlSize(.mini)
                        }
                        Text("\(doneCount)/\(total)")
                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                            .foregroundColor(isActiveCat ? appleCyan : .white.opacity(0.45))
                    }
                } else {
                    Text("\(passedInCat)/\(total)")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundColor(passedInCat == total ? appleGreen.opacity(0.90) : (failedInCat > 0 ? appleRed : appleOrange))
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 11)
            .padding(.bottom, 9)

            Rectangle().fill(Color.white.opacity(0.07)).frame(height: 0.75)

            // Clean Hairline-Separated Rows (NO noisy 22 repeating boxes or "通过" pills!)
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { idx, item in
                    if idx > 0 {
                        Rectangle()
                            .fill(Color.white.opacity(0.055))
                            .frame(height: 0.6)
                            .padding(.leading, 36)
                    }
                    cleanCheckRow(item)
                }
            }
            .padding(.vertical, 3)
        }
        .liquidGlass(cornerRadius: 16, tint: cardTint, tintOpacity: cardTintOpacity, highlightOpacity: isActiveCat ? 0.34 : 0.20, shadowRadius: 10)
    }

    private func cleanCheckRow(_ item: CheckItem) -> some View {
        let displayTitle = PlainCopy.itemTitle(item, mode: state.displayMode)
        let displayDetail = PlainCopy.itemDetail(item, mode: state.displayMode)
        let displayGuidance = PlainCopy.itemGuidance(item, mode: state.displayMode)
        let hasSensitiveIP = containsIPv4(displayDetail)
        let isItemChecking = item.status == .checking

        return VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .center, spacing: 9) {
                // Quiet semantic status indicator (draws eye ONLY when failing/warning!)
                Group {
                    if isItemChecking {
                        ProgressView().controlSize(.mini)
                    } else if item.status == .pass {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 13.5, weight: .medium))
                            .foregroundColor(appleGreen.opacity(0.88))
                    } else if item.status == .warn {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundColor(appleOrange)
                    } else {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(appleRed)
                    }
                }
                .frame(width: 16)

                VStack(alignment: .leading, spacing: 1.5) {
                    Text(displayTitle)
                        .font(.system(size: 12, weight: item.status == .pass ? .medium : .semibold))
                        .foregroundColor(isItemChecking ? .white.opacity(0.55) : .white.opacity(item.status == .pass ? 0.90 : 1.0))
                        .lineLimit(1)
                        .truncationMode(.tail)

                    if !displayDetail.isEmpty {
                        if hasSensitiveIP {
                            SpoilerValue(
                                text: displayDetail,
                                isRevealed: state.isRevealed("item_\(item.id)"),
                                font: .system(size: 10.5, design: state.isPlain ? .default : .monospaced),
                                color: .white.opacity(0.52),
                                onTap: { state.toggleReveal("item_\(item.id)") }
                            )
                        } else {
                            Text(displayDetail)
                                .font(.system(size: 10.5, design: state.isPlain ? .default : .monospaced))
                                .foregroundColor(isItemChecking ? appleCyan.opacity(0.65) : .white.opacity(0.48))
                                .lineLimit(1)
                                .truncationMode(.tail)
                        }
                    }
                }

                Spacer(minLength: 6)

                // ONLY show action buttons when an item actually needs attention!
                if item.status != .pass && item.status != .checking, let action = item.fixAction {
                    Button(PlainCopy.fixButtonTitle(action, mode: state.displayMode)) {
                        state.executeFix(action)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.mini)
                    .tint(item.status == .fail ? appleRed : appleOrange)
                    .disabled(state.isApplying)
                }
            }

            if item.status == .fail || item.status == .warn {
                Text(displayGuidance)
                    .font(.system(size: 10.8))
                    .foregroundColor((item.status == .fail ? appleRed : appleOrange).opacity(0.95))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, 25)
            }
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 7)
        .background(
            item.status == .fail ? appleRed.opacity(0.08) :
            (item.status == .warn ? appleOrange.opacity(0.06) : Color.clear)
        )
    }

    // MARK: - Bottom Liquid Glass Footer with Specular X Author Pill
    private var bottomGlassFooter: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(state.bannerIsError ? appleRed : appleGreen)
                .frame(width: 6.5, height: 6.5)
            Text(state.statusBanner)
                .font(.system(size: 11.5))
                .foregroundColor(.white.opacity(0.70))
                .lineLimit(1)
            Spacer()

            Text("v2.3.2")
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundColor(.white.opacity(0.38))

            // Specular Liquid Glass Clickable X Badge
            Button(action: { state.openURL("https://x.com/hey_matcha404") }) {
                HStack(spacing: 5) {
                    Text("𝕏")
                        .font(.system(size: 12, weight: .heavy))
                        .foregroundColor(.white)
                    Text("抹茶拿铁")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(.white.opacity(0.94))
                    Text("@hey_matcha404")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundColor(appleCyan)
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundColor(.white.opacity(0.75))
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 4)
                .background(.ultraThinMaterial, in: Capsule())
                .background(
                    Capsule().fill(
                        LinearGradient(
                            colors: [appleCyan.opacity(hoverXBadge ? 0.28 : 0.14), appleBlue.opacity(hoverXBadge ? 0.26 : 0.12)],
                            startPoint: .leading, endPoint: .trailing
                        )
                    )
                )
                .overlay(
                    Capsule().strokeBorder(
                        LinearGradient(colors: [Color.white.opacity(0.55), appleCyan.opacity(0.75), Color.white.opacity(0.22)], startPoint: .topLeading, endPoint: .bottomTrailing),
                        lineWidth: 0.9
                    )
                )
                .shadow(color: appleCyan.opacity(hoverXBadge ? 0.45 : 0.20), radius: hoverXBadge ? 8 : 4)
            }
            .buttonStyle(.plain)
            .onHover { hovering in
                hoverXBadge = hovering
                if hovering { NSCursor.pointingHand.push() } else { NSCursor.pop() }
            }
            .help("点击打开抹茶拿铁的 X 主页 (https://x.com/hey_matcha404)")
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 8)
        .background(Color.black.opacity(0.18))
        .overlay(Rectangle().frame(height: 0.6).foregroundColor(Color.white.opacity(0.08)), alignment: .top)
    }

    // MARK: - Clean Apple-Style Helper Views
    private var hairline: some View {
        Rectangle().fill(Color.white.opacity(0.065)).frame(height: 0.6)
    }

    private func cleanMetricCol(title: String, value: String, unit: String, sub: String, good: Bool) -> some View {
        VStack(spacing: 2) {
            Text(title)
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.50))
            HStack(alignment: .firstTextBaseline, spacing: 1) {
                Text(value)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundColor(good ? .white : appleOrange)
                if !unit.isEmpty {
                    Text(unit)
                        .font(.system(size: 9.5, design: .monospaced))
                        .foregroundColor(.white.opacity(0.42))
                }
            }
            Text(sub)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(good ? appleGreen.opacity(0.90) : appleOrange)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
    }

    private func cleanRuleColumn(_ entry: RuleSetEntry) -> some View {
        let dotColor: Color
        let tag: String
        switch entry.state {
        case .upToDate: dotColor = appleGreen; tag = "最新"
        case .updateAvailable: dotColor = appleOrange; tag = "有新版"
        case .missing: dotColor = appleRed; tag = "缺失"
        case .offlineCached: dotColor = appleCyan; tag = "缓存"
        }
        return VStack(spacing: 2) {
            HStack(spacing: 4) {
                Circle().fill(dotColor).frame(width: 5.5, height: 5.5)
                Text(entry.label)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.white.opacity(0.92))
            }
            Text(state.isPlain ? (entry.state == .upToDate ? "已同步" : tag) : "\(tag) · \(entry.localBytes)B")
                .font(.system(size: 9.5, design: state.isPlain ? .default : .monospaced))
                .foregroundColor(.white.opacity(0.58))
            Text(entry.updatedAt)
                .font(.system(size: 9, design: .monospaced))
                .foregroundColor(.white.opacity(0.38))
        }
        .frame(maxWidth: .infinity)
    }

    private func glassInfoRow(_ label: String, _ value: String, accent: Color? = nil) -> some View {
        HStack(spacing: 6) {
            Text(label)
                .font(.system(size: 11))
                .foregroundColor(.white.opacity(0.50))
                .fixedSize(horizontal: true, vertical: false)
            Spacer(minLength: 4)
            Text(value)
                .font(.system(size: 10.8, weight: .medium, design: state.isPlain ? .default : .monospaced))
                .foregroundColor(accent ?? .white.opacity(0.90))
                .lineLimit(1)
                .minimumScaleFactor(0.82)
                .allowsTightening(true)
                .truncationMode(.tail)
        }
    }

    private func glassSpoilerRow(_ label: String, _ value: String, key revealKey: String) -> some View {
        HStack(spacing: 8) {
            Text(label)
                .font(.system(size: 11))
                .foregroundColor(.white.opacity(0.50))
            Spacer(minLength: 6)
            SpoilerValue(
                text: value,
                isRevealed: state.isRevealed(revealKey),
                font: .system(size: 11, weight: .medium, design: .monospaced),
                color: .white.opacity(0.88),
                onTap: { state.toggleReveal(revealKey) }
            )
        }
    }

    private func containsIPv4(_ text: String) -> Bool {
        SystemEngine.regexMatch(#"\b\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}\b"#, in: text)
    }

    private func filterLabel(_ mode: AppState.FilterMode) -> String {
        switch mode {
        case .all: return "全部 (\(state.items.count))"
        case .issues: return state.isPlain ? "有问题 (\(state.failCount + state.warnCount))" : "待修 (\(state.failCount + state.warnCount))"
        case .passed: return state.isPlain ? "正常 (\(state.passCount))" : "通过 (\(state.passCount))"
        }
    }

    private func labeledField<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(.white.opacity(0.55))
            content()
        }
    }
}

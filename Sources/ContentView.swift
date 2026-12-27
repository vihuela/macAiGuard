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
        Text(text)
            .font(font)
            .foregroundColor(color)
            .lineLimit(1)
            .truncationMode(.tail)
            .blur(radius: isRevealed ? 0 : 7.0)
            .opacity(isRevealed ? 1 : 0.25)
            .padding(.horizontal, isRevealed ? 0 : 3)
            .padding(.vertical, isRevealed ? 0 : 1)
            .overlay {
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
            .fixedSize(horizontal: false, vertical: true)
            .contentShape(Rectangle())
            .onTapGesture {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                    onTap()
                }
            }
            .onHover { h in
                isHovered = h
                if h { NSCursor.pointingHand.set() } else { NSCursor.arrow.set() }
            }
            .help(isRevealed ? "点击重新隐藏" : "隐私打码中 · 点击散开查看")
    }
}

// MARK: - Main Apple Liquid Glass View
struct ContentView: View {
    @ObservedObject var state: AppState
    @State private var hoverXBadge = false

    // Restrained Apple HIG semantic palette
    private let appleBlue = Color(red: 0.04, green: 0.52, blue: 1.0)      // #0A84FF
    private let appleCyan = Color(red: 0.39, green: 0.82, blue: 1.0)      // #64D2FF
    private let appleGreen = Color(red: 0.19, green: 0.82, blue: 0.35)    // #30D158
    private let appleRed = Color(red: 1.0, green: 0.27, blue: 0.23)       // #FF453A
    private let appleOrange = Color(red: 1.0, green: 0.62, blue: 0.04)    // #FF9F0A

    // 3-Pillar Balanced Bento (Top Row: 7 Clash + 7 Common AI; Bottom Full-Width Card: 8 Claude-Only in 4+4)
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
        .frame(minWidth: 1180, minHeight: 740)
        .onAppear {
            state.bootstrap()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                adjustWindowHeight(animated: false, centerOnScreen: true)
            }
        }
        .onChange(of: state.sidebarTab) { _ in
            adjustWindowHeight(animated: true, centerOnScreen: false)
        }
        .onChange(of: state.displayMode) { _ in
            adjustWindowHeight(animated: true, centerOnScreen: false)
        }
        .onChange(of: state.kycShareActive) { _ in
            if state.sidebarTab == .setup {
                adjustWindowHeight(animated: true, centerOnScreen: false)
            }
        }
        .onChange(of: state.showAdvanced) { _ in
            if state.sidebarTab == .setup {
                adjustWindowHeight(animated: true, centerOnScreen: false)
            }
        }
    }

    /// Automatically fits window height to show all content cleanly per tab, clamped safely within screen visibleFrame.
    private func adjustWindowHeight(animated: Bool, centerOnScreen: Bool) {
        guard let window = NSApp.windows.first(where: { $0.isVisible && $0.level == .normal && $0.frame.width > 600 })
            ?? NSApp.windows.first(where: { $0.level == .normal && $0.frame.width > 600 }) else { return }

        let screen = window.screen ?? NSScreen.main
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 40, width: 1440, height: 900)

        var desiredHeight: CGFloat
        if state.sidebarTab == .overview {
            desiredHeight = state.isPlain ? 805 : 835
        } else {
            desiredHeight = 1000
            if state.kycShareActive { desiredHeight += 110 }
            if state.showAdvanced && !state.isPlain { desiredHeight += 120 }
        }

        let maxAllowed = max(740, visible.height - 16)
        let targetH = min(desiredHeight, maxAllowed)
        let targetW = max(window.frame.width, 1240)

        var newFrame = window.frame
        newFrame.size.width = min(targetW, visible.width - 24)
        newFrame.size.height = targetH

        if centerOnScreen {
            newFrame.origin.x = visible.midX - newFrame.size.width / 2
            newFrame.origin.y = visible.midY - newFrame.size.height / 2
        } else {
            // Keep top edge anchored like native macOS System Settings; nudge up only if bottom would clip
            newFrame.origin.y = window.frame.maxY - targetH
            if newFrame.origin.y < visible.minY + 8 {
                newFrame.origin.y = visible.minY + 8
            }
            if newFrame.maxY > visible.maxY - 8 {
                newFrame.origin.y = visible.maxY - 8 - targetH
            }
        }

        window.setFrame(newFrame, display: true, animate: animated)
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

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 7) {
                    Text("AI Hydra Guard")
                        .font(.system(size: 15.5, weight: .semibold))
                        .foregroundColor(.white)
                    Text("AI 九头蛇守卫")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.white.opacity(0.55))

                    // Pure-Local & Zero-Upload Trust Badge
                    HStack(spacing: 3.5) {
                        Image(systemName: "lock.shield.fill")
                            .font(.system(size: 9.5, weight: .semibold))
                        Text(state.isPlain ? "纯本地检测 · 零上传 · 账密不出机" : "100% 本地闭环 · 零遥测 · 开源可审")
                            .font(.system(size: 10, weight: .medium))
                    }
                    .foregroundColor(appleGreen.opacity(0.95))
                    .padding(.horizontal, 7.5)
                    .padding(.vertical, 2.5)
                    .background(appleGreen.opacity(0.11), in: Capsule())
                    .overlay(Capsule().strokeBorder(appleGreen.opacity(0.32), lineWidth: 0.65))
                    .help("所有配置检测与写入均 100% 在你的本机完成，绝不上传任何账密、IP 或个人数据到云端")
                }
                Text(state.isPlain ? "本地安全体检与一键防封部署，支持原有 VPN 与全球合规独享宽带" : "全链路本地安全巡检 · 零云端依赖 · 原有 VPN 满血加固与独享静态住宅")
                    .font(.system(size: 11))
                    .foregroundColor(.white.opacity(0.50))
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
                state.refreshVPNNodePurity()
                state.refreshRoutingDashboard()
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
                VStack(alignment: .leading, spacing: state.sidebarTab == .setup ? 8 : 11) {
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

    // MARK: - Tab 1: Overview (3 Serene Liquid Glass Cards, Always Rich Even Without Dedicated IP!)
    @ViewBuilder
    private var overviewTabContent: some View {
        ipPurityGlassCard
        aiRulesetGlassCard
        localSummaryGlassCard
    }

    // Card 1: Unified Multi-Source IP Purity Card (Switch between 专属宽带 & 当前 VPN 节点!)
    private var ipPurityGlassCard: some View {
        VStack(alignment: .leading, spacing: 11) {
            // Header with inline Liquid Glass switcher: 专属宽带 | 当前 VPN
            HStack(spacing: 8) {
                LiquidGlassSegmentedControl(
                    options: AppState.IPPanelTab.allCases,
                    selection: $state.ipPanelTab,
                    compact: true,
                    label: { tab in
                        if tab == .dedicated {
                            return state.isPlain ? "专属宽带" : "独享住宅"
                        }
                        return state.isPlain ? "当前 VPN" : "当前节点"
                    }
                )
                .frame(width: 176)

                Spacer()

                Button(action: {
                    if state.ipPanelTab == .dedicated {
                        state.refreshIPPurity(forceRefresh: true)
                    } else {
                        state.refreshVPNNodePurity(forceRefresh: true)
                    }
                }) {
                    let loading = (state.ipPanelTab == .dedicated) ? state.isLoadingIP : state.isLoadingVPN
                    if loading {
                        ProgressView().controlSize(.mini)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(.white.opacity(0.60))
                    }
                }
                .buttonStyle(.plain)
                .disabled(state.ipPanelTab == .dedicated ? state.isLoadingIP : state.isLoadingVPN)
                .help(state.ipPanelTab == .dedicated ? "重新检测独享专线纯净度" : "重新检测当前 VPN 节点与出口纯净度")
            }

            if state.ipPanelTab == .dedicated {
                if state.config.server.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 6) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(appleCyan)
                            Text("当前使用原有 VPN 节点（独享 IP 为可选）")
                                .font(.system(size: 12.2, weight: .semibold))
                                .foregroundColor(.white.opacity(0.92))
                        }
                        Text("不用买独立 IP，本 App 的 Clash 满血、AI 通用加固、Claude 防封和手机 KYC 功能全部可直接用。如需更极致的防降智/防封，可随时可选升级美/日/英/新等合规地区静态住宅 IP。")
                            .font(.system(size: 11.2))
                            .foregroundColor(.white.opacity(0.66))
                            .fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 8) {
                            Button(action: { state.sidebarTab = .setup }) {
                                Text("可选升级 · 去填专线")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 6)
                                    .background(Capsule().fill(appleBlue))
                            }
                            .buttonStyle(.plain)

                            Button(action: {
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                    state.ipPanelTab = .currentVPN
                                }
                            }) {
                                Text("看当前 VPN 体检")
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundColor(.white.opacity(0.88))
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 6)
                                    .background(.ultraThinMaterial, in: Capsule())
                                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 0.7))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 8)
                } else if let r = state.ipReport {
                    renderPurityReportBody(r, revealPrefix: "hero", nodeBanner: nil)
                } else {
                    HStack(spacing: 10) {
                        ProgressView().controlSize(.small)
                        Text(state.isPlain ? "正在检测你的美国专属宽带干不干净..." : "正在测算多源 IP 纯净度与欺诈评分...")
                            .font(.system(size: 12))
                            .foregroundColor(.white.opacity(0.60))
                    }
                    .padding(.vertical, 20)
                }
            } else {
                // Current Live VPN Node Purity View (Same rich metrics as Dedicated IP!)
                if let snap = state.vpnSnapshot {
                    let badge = snap.nodeType.isEmpty ? snap.nodeName : "\(snap.nodeName) · \(snap.nodeType)"
                    renderPurityReportBody(snap.report, revealPrefix: "vpn", nodeBanner: badge)
                } else if state.isLoadingVPN {
                    HStack(spacing: 10) {
                        ProgressView().controlSize(.small)
                        Text(state.isPlain ? "正在检测当前 VPN 节点与出口纯净度..." : "正在读取 Clash 当前节点并测算多源纯净度...")
                            .font(.system(size: 12))
                            .foregroundColor(.white.opacity(0.60))
                    }
                    .padding(.vertical, 20)
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(state.isPlain ? "尚未检测到运行中的 Clash VPN 节点" : "Clash 端口未就绪，暂无法读取当前 VPN 节点")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(appleOrange)
                        Text("启动 Clash Verge 并连上任意节点后，点右上角刷新即可查看当前 VPN 节点的纯净度、风控打分和运营商属性。")
                            .font(.system(size: 11))
                            .foregroundColor(.white.opacity(0.58))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.vertical, 10)
                }
            }
        }
        .padding(14)
        .liquidGlass(cornerRadius: 18, tint: state.ipPanelTab == .dedicated ? appleCyan : appleBlue, tintOpacity: 0.035, highlightOpacity: 0.28)
    }

    @ViewBuilder
    private func renderPurityReportBody(_ r: IPPurityReport, revealPrefix: String, nodeBanner: String?) -> some View {
        // Optional Live VPN Node Strip (shown in 当前 VPN tab)
        if let nodeBanner {
            HStack(spacing: 6) {
                Circle().fill(appleCyan).frame(width: 6, height: 6)
                Text(state.isPlain ? "当前节点" : "活跃节点")
                    .font(.system(size: 10.2, weight: .medium))
                    .foregroundColor(.white.opacity(0.52))
                Text(nodeBanner)
                    .font(.system(size: 10.8, weight: .semibold))
                    .foregroundColor(.white.opacity(0.92))
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }

        // Hero Grade + Masked IP
        HStack(alignment: .center, spacing: 13) {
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
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundColor(r.gradeColor)
                    Text("\(r.purityScore)")
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        .foregroundColor(.white.opacity(0.75))
                }
            }
            .frame(width: 54, height: 54)

            VStack(alignment: .leading, spacing: 2.5) {
                HStack(spacing: 6) {
                    SpoilerValue(
                        text: r.ip,
                        isRevealed: state.isRevealed("\(revealPrefix)_ip"),
                        font: .system(size: 14.5, weight: .semibold, design: .monospaced),
                        color: .white,
                        onTap: { state.toggleReveal("\(revealPrefix)_ip") }
                    )
                    Button(action: { state.copyText(r.ip, label: revealPrefix == "vpn" ? "当前 VPN 出口 IP" : (state.isPlain ? "专属宽带地址" : "静态住宅 IP")) }) {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 11))
                            .foregroundColor(.white.opacity(0.45))
                    }
                    .buttonStyle(.plain)
                    .help(state.isPlain ? "复制地址" : "复制 IP")
                }
                Text(PlainCopy.gradeLabel(r, mode: state.displayMode))
                    .font(.system(size: 11.8, weight: .medium))
                    .foregroundColor(r.gradeColor)
                    .lineLimit(1)
                Text("\(r.city), \(r.regionName) · \(r.countryCode)")
                    .font(.system(size: 10.8))
                    .foregroundColor(.white.opacity(0.52))
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }

        // Quiet 3-Column Metrics separated by vertical hairlines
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
                value: r.hosting ? "机房" : (r.ipApiProxy ? (state.isPlain ? "公共代理" : "Proxy") : (state.isPlain ? "真实宽带" : "原生")),
                unit: "",
                sub: state.isPlain
                    ? (r.hosting ? "容易降智" : (r.ipApiProxy ? "标记代理" : "非机房"))
                    : (r.ipApiProxy ? "Proxy" : (r.hosting ? "Hosting" : "非机房ISP")),
                good: !r.hosting && !r.ipApiProxy
            )
        }
        .padding(.vertical, 7)
        .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 11, style: .continuous))

        // Plain Mode omits cryptic CIDR / ASN / rDNS / cross-source tech rows
        VStack(spacing: 6.5) {
            if state.isPlain {
                glassInfoRow("所在位置", "\(PlainCopy.friendlyCountry(r.countryCode, fallback: r.country)) · \(r.city)")
                hairline
                glassInfoRow("电脑对齐时间", PlainCopy.friendlyTimezone(r.timezone))
                hairline
                glassInfoRow("宽带运营商", r.isp.isEmpty ? "—" : r.isp)
                hairline
                glassInfoRow("纯净度结论", r.isCleanResidential ? "通过多平台交叉核验，适合主力 AI" : "存在机房或代理特征，Claude 建议配独享宽带", accent: r.isCleanResidential ? appleGreen.opacity(0.92) : appleOrange)
            } else {
                glassSpoilerRow("IP 范围 (CIDR)", r.cidrRange.isEmpty ? "—" : r.cidrRange, key: "\(revealPrefix)_cidr")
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
            let vpnLine: String = {
                if let snap = state.vpnSnapshot {
                    return "\(snap.nodeName)（\(snap.report.grade)级 · \(snap.report.purityScore)分）"
                }
                return state.isLoadingVPN ? "检测中..." : "未检测到活跃节点"
            }()
            VStack(spacing: 6) {
                if state.isPlain {
                    Button(action: {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                            state.ipPanelTab = .currentVPN
                        }
                    }) {
                        glassInfoRow("当前 VPN 节点", vpnLine, accent: state.vpnSnapshot?.report.gradeColor ?? .white.opacity(0.75))
                    }
                    .buttonStyle(.plain)
                    .help("点击查看当前 VPN 节点的完整纯净度体检")
                    hairline
                    let regionName = PlainCopy.friendlyCountry(state.ipReport?.countryCode ?? state.config.countryCode, fallback: "海外")
                    glassInfoRow("AI 专线模式", state.config.isISPComplete ? "独享\(regionName)静态住宅（已加密）" : "原有 VPN 节点（可选升级独享）", accent: state.config.isISPComplete ? appleGreen.opacity(0.9) : appleCyan)
                    hairline
                    glassInfoRow("当前网络", "\(state.config.activeNetworkService)（防定位泄露已开启）")
                } else {
                    Button(action: {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                            state.ipPanelTab = .currentVPN
                        }
                    }) {
                        glassInfoRow("当前 VPN", vpnLine, accent: state.vpnSnapshot?.report.gradeColor ?? .white.opacity(0.75))
                    }
                    .buttonStyle(.plain)
                    hairline
                    glassInfoRow("AI 出口", state.config.isISPComplete ? "SOCKS5 :\(state.config.port)  →  Clash :\(state.config.clashPort)" : "原有 VPN 节点 → Clash :\(state.config.clashPort)")
                    hairline
                    glassInfoRow("Claude CLI", safeClaudePath)
                }
            }
        }
        .padding(14)
        .liquidGlass(cornerRadius: 16, tint: .white, tintOpacity: 0.03, highlightOpacity: 0.20)
    }

    // MARK: - Tab 2: 4-Step End-to-End Closed Loop (Buy IP -> Auto Config -> Claude Web/CLI -> Phone KYC Share)
    @ViewBuilder
    private var setupTabContent: some View {
        // STEP 1: Live Current VPN Risk Diagnosis + Optional Static Residential IP Upgrade (Global Regions)
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                stepBadge("1", color: appleCyan)
                Text(state.isPlain ? "买独享静态住宅（可选升级）" : "独享静态住宅 IP（美/日/英/新 · 可选）")
                    .font(.system(size: 12.2, weight: .semibold))
                    .foregroundColor(.white.opacity(0.92))
                Spacer()
                Text("约 $4/月")
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .foregroundColor(appleGreen.opacity(0.92))
            }

            // Live VPN Node Risk Guidance Strip (visually guides user based on their REAL current VPN score!)
            if let snap = state.vpnSnapshot {
                let r = snap.report
                let isClean = r.isCleanResidential && r.purityScore >= 80
                let riskReason = r.hosting ? "机房属性" : (r.ipApiProxy || r.proxyCheckProxy ? "公共代理特征" : "风控偏高")
                HStack(alignment: .center, spacing: 7) {
                    Image(systemName: isClean ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(isClean ? appleGreen : appleOrange)
                    Text(isClean
                         ? "当前 VPN（\(snap.nodeName)）\(r.grade)级 · \(r.purityScore)分较干净，可直接跳第 2 步一键配好"
                         : "当前 VPN（\(snap.nodeName)）仅 \(r.grade)级 · \(r.purityScore)分（\(riskReason)），易降智/封号，建议升级独享")
                        .font(.system(size: 10.3, weight: .medium))
                        .foregroundColor(isClean ? appleGreen.opacity(0.95) : Color(red: 1.0, green: 0.84, blue: 0.56))
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    Button("详情") {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                            state.ipPanelTab = .currentVPN
                            state.sidebarTab = .overview
                        }
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(appleCyan)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2.5)
                    .background(Color.white.opacity(0.08), in: Capsule())
                }
                .padding(.horizontal, 8.5)
                .padding(.vertical, 6)
                .background((isClean ? appleGreen : appleOrange).opacity(0.10), in: RoundedRectangle(cornerRadius: 8.5, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 8.5, style: .continuous).strokeBorder((isClean ? appleGreen : appleOrange).opacity(0.28), lineWidth: 0.7))
            } else if state.isLoadingVPN {
                HStack(spacing: 6) {
                    ProgressView().controlSize(.mini)
                    Text("正在评估当前 VPN 节点风控，帮你判断是否需要独享 IP...")
                        .font(.system(size: 10.3))
                        .foregroundColor(.white.opacity(0.58))
                }
                .padding(.vertical, 2)
            }

            HStack(spacing: 6) {
                Button(action: { state.openURL(iproyalInviteURL) }) {
                    HStack(spacing: 5) {
                        Text(state.isPlain ? "前往 IPRoyal 购买（邀请链接）" : "打开 IPRoyal 邀请通道")
                            .font(.system(size: 11.8, weight: .semibold))
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 9.8, weight: .bold))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 5.5)
                    .background(
                        RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                            .fill(LinearGradient(colors: [appleBlue, appleCyan.opacity(0.85)], startPoint: .leading, endPoint: .trailing))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.28), lineWidth: 0.75)
                    )
                }
                .buttonStyle(.plain)
                .help(iproyalInviteURL)

                Button(action: { state.copyText(iproyalInviteURL, label: "IPRoyal 邀请链接") }) {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.white.opacity(0.82))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5.5)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 8.5, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 8.5, style: .continuous).strokeBorder(Color.white.opacity(0.18), lineWidth: 0.75))
                }
                .buttonStyle(.plain)
                .help("复制邀请链接：\(iproyalInviteURL)")
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("① 左侧点「代理 → ISP」→「创建新的订单」")
                Text("② 选「专属代理」+「30 Days+」，数量改回「1 代理服务器」（默认勾 5 个）")
                Text("③ 点「添加国家」选合规地区（推荐美国 / 日本 / 英国 / 新加坡）下单")
                Text("④ 回「ISP」协议改「SOCKS5」（端口变 12324），点「复制代理」粘到第 2 步")
            }
            .font(.system(size: 10.2))
            .foregroundColor(.white.opacity(0.68))
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(11)
        .liquidGlass(cornerRadius: 15, tint: appleCyan, tintOpacity: 0.05, highlightOpacity: 0.30)

        // STEP 2: Paste Proxy Info & One-Click Configure Entire Stack
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                stepBadge("2", color: appleBlue)
                Text(state.isPlain ? "填入专线并一键配好本机" : "填写静态住宅并一键部署")
                    .font(.system(size: 12.2, weight: .semibold))
                    .foregroundColor(.white.opacity(0.92))
                Spacer()
                if state.config.isISPComplete {
                    HStack(spacing: 4) {
                        Circle().fill(appleGreen).frame(width: 6, height: 6)
                        Text("已就绪")
                            .font(.system(size: 10.8, weight: .medium))
                            .foregroundColor(appleGreen)
                    }
                }
            }

            // Quick one-line paste bar integrated cleanly inside Step 2
            HStack(spacing: 6) {
                TextField(state.isPlain ? "把买到的那串专线整行粘这里" : "粘贴 HOST:PORT:USER:PASS", text: $state.quickPasteLine)
                    .textFieldStyle(.roundedBorder)
                    .controlSize(.small)
                    .font(.system(size: 11.5, design: .monospaced))
                Button(state.isPlain ? "自动填" : "解析") { state.parseQuickPaste() }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(state.quickPasteLine.trimmingCharacters(in: .whitespaces).isEmpty)
            }

            labeledField(state.isPlain ? "独享静态 IP（可选）" : "静态住宅 IP（支持多国）") {
                HStack(spacing: 6) {
                    if state.privacyMode && !state.isRevealed("setup_ip") && !state.config.server.isEmpty {
                        SpoilerValue(
                            text: state.config.server,
                            isRevealed: false,
                            font: .system(size: 12, design: .monospaced),
                            onTap: { state.toggleReveal("setup_ip") }
                        )
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3.5)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 6))
                    } else {
                        TextField("例如 203.0.113.10", text: $state.config.server)
                            .textFieldStyle(.roundedBorder)
                            .controlSize(.small)
                            .font(.system(size: 12, design: .monospaced))
                    }
                    Button(state.isPlain ? "测干净度" : "测纯净度") { state.refreshIPPurity(forceRefresh: true) }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                }
            }

            HStack(spacing: 8) {
                labeledField(state.isPlain ? "连接端口" : "SOCKS5 端口") {
                    TextField("12324", text: $state.config.port)
                        .textFieldStyle(.roundedBorder)
                        .controlSize(.small)
                        .font(.system(size: 12, design: .monospaced))
                }
                .frame(width: 92)

                labeledField(state.isPlain ? "所在时区（自动填）" : "时区（自动对齐）") {
                    TextField("America/Los_Angeles", text: $state.config.timezone)
                        .textFieldStyle(.roundedBorder)
                        .controlSize(.small)
                        .font(.system(size: 11.5, design: .monospaced))
                }
            }

            if state.config.port.trimmingCharacters(in: .whitespaces) == "12323" {
                Text(state.isPlain ? "⚠️ 提醒：12323 端口连 Claude/Gemini 会频繁断线，请改成 12324" : "⚠️ 警告：IPRoyal 12323(HTTP) 连 Claude/Gemini 会中断，请改为 12324(SOCKS5)")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(appleRed)
            }

            HStack(spacing: 8) {
                labeledField(state.isPlain ? "专线账号" : "代理用户名") {
                    if state.privacyMode && !state.isRevealed("setup_user") && !state.config.username.isEmpty {
                        SpoilerValue(
                            text: state.config.username,
                            isRevealed: false,
                            font: .system(size: 11.5, design: .monospaced),
                            onTap: { state.toggleReveal("setup_user") }
                        )
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3.5)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 6))
                    } else {
                        TextField(state.isPlain ? "专线账号" : "用户名", text: $state.config.username)
                            .textFieldStyle(.roundedBorder)
                            .controlSize(.small)
                            .font(.system(size: 11.5, design: .monospaced))
                    }
                }

                labeledField(state.isPlain ? "专线密码" : "代理密码") {
                    HStack(spacing: 4) {
                        if state.showPassword {
                            TextField(state.isPlain ? "专线密码" : "密码", text: $state.config.password)
                                .textFieldStyle(.roundedBorder)
                                .controlSize(.small)
                                .font(.system(size: 11.5, design: .monospaced))
                        } else {
                            SecureField(state.isPlain ? "专线密码" : "密码", text: $state.config.password)
                                .textFieldStyle(.roundedBorder)
                                .controlSize(.small)
                                .font(.system(size: 11.5, design: .monospaced))
                        }
                        Button(action: { state.showPassword.toggle() }) {
                            Image(systemName: state.showPassword ? "eye.slash" : "eye")
                                .font(.system(size: 11))
                                .foregroundColor(.white.opacity(0.55))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if !state.isPlain {
                DisclosureGroup("高级本机路径（已自动识别）", isExpanded: $state.showAdvanced) {
                    VStack(alignment: .leading, spacing: 6) {
                        labeledField("Clash 端口") {
                            TextField("7897", text: $state.config.clashPort)
                                .textFieldStyle(.roundedBorder)
                                .controlSize(.small)
                                .font(.system(size: 11.5, design: .monospaced))
                        }
                        labeledField("真实 Claude 路径") {
                            TextField("/opt/homebrew/bin/claude", text: $state.config.realClaudePath)
                                .textFieldStyle(.roundedBorder)
                                .controlSize(.small)
                                .font(.system(size: 11, design: .monospaced))
                        }
                        labeledField("活跃网卡") {
                            TextField("Wi-Fi", text: $state.config.activeNetworkService)
                                .textFieldStyle(.roundedBorder)
                                .controlSize(.small)
                                .font(.system(size: 11.5))
                        }
                    }
                    .padding(.top, 4)
                }
                .font(.system(size: 11.5))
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
                         : (state.config.isISPComplete
                            ? (state.isPlain ? "一键配好并帮我检查（含独享宽带）" : "一键应用全部配置并自检")
                            : (state.isPlain ? "一键配好（Clash 满血 + AI 加固）" : "一键应用配置（原有 VPN 模式）")))
                        .font(.system(size: 12.2, weight: .semibold))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6.5)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(LinearGradient(colors: [appleBlue, Color(red: 0.06, green: 0.62, blue: 0.55)], startPoint: .leading, endPoint: .trailing))
                )
            }
            .buttonStyle(.plain)
            .disabled(state.isApplying || state.config.hasPartialISPInput || (state.config.isISPComplete && state.config.port.trimmingCharacters(in: .whitespaces) == "12323"))
            .opacity((state.isApplying || state.config.hasPartialISPInput || (state.config.isISPComplete && state.config.port.trimmingCharacters(in: .whitespaces) == "12323")) ? 0.45 : 1)

            HStack(spacing: 6) {
                Text(state.isPlain ? "独享 IP 可留空：直接点上方即可启用满血与防封；写前自动备份。" : "独享 IP 可留空（原有 VPN 模式）；写入前自动备份。")
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.45))
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 4)
                if let latest = state.backups.first {
                    Button(action: { state.requestRestoreBackupWithConfirmation() }) {
                        HStack(spacing: 3) {
                            Image(systemName: "arrow.uturn.backward")
                                .font(.system(size: 9, weight: .semibold))
                            Text("恢复备份…")
                                .font(.system(size: 10, weight: .medium))
                        }
                        .foregroundColor(appleCyan.opacity(0.88))
                    }
                    .buttonStyle(.plain)
                    .disabled(state.isApplying || state.isScanning)
                    .help("还原最近一次配置备份（\(SystemEngine.formatBackupStamp(latest))，会弹窗二次确认）")
                }
            }
        }
        .padding(11)
        .liquidGlass(cornerRadius: 15)

        // STEP 3: Fingerprint Browser + Claude Web/CLI Authorization + 4 Red Lines
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                stepBadge("3", color: appleGreen)
                Text(state.isPlain ? "独立登录 Claude（完成全套闭环）" : "环境隔离、Claude 授权与四条红线")
                    .font(.system(size: 12.2, weight: .semibold))
                    .foregroundColor(.white.opacity(0.92))
            }

            if state.isPlain {
                VStack(alignment: .leading, spacing: 3) {
                    Text("① 网页版：用独立指纹浏览器（RoxyBrowser）填代理 127.0.0.1:\(state.config.clashPort)、\(PlainCopy.friendlyTimezone(state.config.timezone))、关定位，在里面登 Claude/绑卡。")
                    Text("② 命令行（可选）：终端跑下方命令，把网址粘进指纹浏览器点同意：")
                }
                .font(.system(size: 10.3))
                .foregroundColor(.white.opacity(0.70))
                .fixedSize(horizontal: false, vertical: true)
            } else {
                VStack(alignment: .leading, spacing: 3) {
                    Text("① RoxyBrowser：SOCKS5 127.0.0.1:\(state.config.clashPort)，时区 \(state.config.timezone)，禁定位与 WebRTC，完成网页登录/绑卡。")
                    Text("② CLI 授权（绝不在主力 Chrome）：终端跑下方命令，链接粘进 RoxyBrowser 点 Authorize：")
                }
                .font(.system(size: 10.3))
                .foregroundColor(.white.opacity(0.70))
                .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                Text("BROWSER=echo claude auth login --claudeai")
                    .font(.system(size: 10.2, design: .monospaced))
                    .foregroundColor(appleCyan)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer()
                Button("复制") { state.copyText("BROWSER=echo claude auth login --claudeai", label: state.isPlain ? "登录命令" : "OAuth 桥接命令") }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 5)
            .background(Color.black.opacity(0.28), in: RoundedRectangle(cornerRadius: 7))

            hairline

            VStack(alignment: .leading, spacing: 2) {
                if state.isPlain {
                    Text("• 始终保持「规则模式」，切地区只动普通节点 · 严禁切 12323 端口")
                    Text("• 别乱领官方免费额度 · 主力 Chrome 永不登 Claude，不共 IP 帮他人注册")
                } else {
                    Text("• Clash 永保「规则模式」，切地区只改 Proxies · 严禁切 HTTP 12323")
                    Text("• 别乱领官方免费额度（「鸡蛋」）· 主力 Chrome 永不登 Claude，不共 IP")
                }
            }
            .font(.system(size: 10.1))
            .foregroundColor(.white.opacity(0.60))
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(11)
        .liquidGlass(cornerRadius: 15, tint: appleGreen, tintOpacity: 0.035, highlightOpacity: 0.22)

        // STEP 4 (On-Demand): Temporary Phone Same-IP Share for KYC (Runtime-Only, Zero Config Mutation!)
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                stepBadge("4", color: appleOrange)
                Text(state.isPlain ? "手机临时同 IP 过 KYC（按需）" : "手机临时同 IP 过 KYC（零改配置）")
                    .font(.system(size: 12.2, weight: .semibold))
                    .foregroundColor(.white.opacity(0.92))
                Spacer()
                HStack(spacing: 4) {
                    Circle()
                        .fill(state.kycShareActive ? appleOrange : .white.opacity(0.30))
                        .frame(width: 6, height: 6)
                    Text(state.kycShareActive ? "共享中" : "已关闭")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(state.kycShareActive ? appleOrange : .white.opacity(0.48))
                }
            }

            Text(state.isPlain
                 ? "手机过人脸/证件 KYC 时临时开启：仅改内存开关，不碰任何已有配置，用完一键还原。"
                 : "通过 Mihomo 运行时 API 临时开 allow-lan，零改动磁盘配置；用完一键还原，重启自动关。")
                .font(.system(size: 10.2))
                .foregroundColor(.white.opacity(0.66))
                .fixedSize(horizontal: false, vertical: true)

            if state.kycShareActive {
                let displayIP = state.macHotspotIP.isEmpty ? (state.macWifiIP.isEmpty ? "请查看本机 Wi-Fi IP" : state.macWifiIP) : state.macHotspotIP
                let ipKind = state.macHotspotIP.isEmpty ? "同 Wi-Fi 服务器" : "Mac 热点服务器"

                VStack(spacing: 5) {
                    HStack(spacing: 6) {
                        Text(ipKind)
                            .font(.system(size: 10.5))
                            .foregroundColor(.white.opacity(0.55))
                        Spacer()
                        SpoilerValue(
                            text: displayIP,
                            isRevealed: state.isRevealed("kyc_lan_ip"),
                            font: .system(size: 11.2, weight: .semibold, design: .monospaced),
                            color: appleCyan,
                            onTap: { state.toggleReveal("kyc_lan_ip") }
                        )
                        Button(action: { state.refreshKYCShareStatus() }) {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundColor(.white.opacity(0.65))
                        }
                        .buttonStyle(.plain)
                        .help("刷新本机 Wi-Fi / 热点局域网地址")
                        Button("复制") { state.copyText(displayIP, label: "Mac 局域网地址") }
                            .buttonStyle(.bordered)
                            .controlSize(.mini)
                    }
                    hairline
                    HStack(spacing: 6) {
                        Text("手机代理端口")
                            .font(.system(size: 10.5))
                            .foregroundColor(.white.opacity(0.55))
                        Spacer()
                        Text(state.config.clashPort)
                            .font(.system(size: 11.2, weight: .semibold, design: .monospaced))
                            .foregroundColor(.white.opacity(0.92))
                        Button("复制") { state.copyText(state.config.clashPort, label: "代理端口") }
                            .buttonStyle(.bordered)
                            .controlSize(.mini)
                    }
                }
                .padding(8)
                .background(Color.black.opacity(0.26), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                Text("手机连同一 Wi-Fi（或点右侧开 Mac 热点）→ Wi-Fi 代理选「手动」填上方地址端口 → 过完改回关闭并还原")
                    .font(.system(size: 10.1))
                    .foregroundColor(.white.opacity(0.66))
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 6) {
                Button(action: { state.toggleTemporaryKYCShare(enable: !state.kycShareActive) }) {
                    HStack(spacing: 5) {
                        if state.isTogglingKYC {
                            ProgressView().controlSize(.mini)
                        } else {
                            Image(systemName: state.kycShareActive ? "arrow.uturn.backward.circle.fill" : "iphone.radiowaves.left.and.right")
                                .font(.system(size: 11, weight: .semibold))
                        }
                        Text(state.kycShareActive
                             ? (state.isPlain ? "KYC 完成 · 一键关闭并还原" : "一键关闭 allow-lan 并还原")
                             : (state.isPlain ? "临时开启手机同 IP 共享" : "临时开启局域网共享 (allow-lan)"))
                            .font(.system(size: 11.5, weight: .semibold))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                            .fill(state.kycShareActive
                                  ? LinearGradient(colors: [appleRed, appleOrange], startPoint: .leading, endPoint: .trailing)
                                  : LinearGradient(colors: [appleOrange.opacity(0.90), appleOrange.opacity(0.72)], startPoint: .leading, endPoint: .trailing))
                    )
                    .overlay(RoundedRectangle(cornerRadius: 8.5, style: .continuous).strokeBorder(Color.white.opacity(0.24), lineWidth: 0.75))
                }
                .buttonStyle(.plain)
                .disabled(state.isTogglingKYC)

                Button(action: { state.openInternetSharingSettings() }) {
                    Image(systemName: "personalhotspot")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(.white.opacity(0.84))
                        .padding(.horizontal, 8.5)
                        .padding(.vertical, 6)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 8.5, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 8.5, style: .continuous).strokeBorder(Color.white.opacity(0.18), lineWidth: 0.75))
                }
                .buttonStyle(.plain)
                .help("打开 macOS「系统设置 → 互联网共享」（如需用 Mac 开热点给手机连）")
            }
        }
        .padding(11)
        .liquidGlass(cornerRadius: 15, tint: appleOrange, tintOpacity: state.kycShareActive ? 0.08 : 0.035, highlightOpacity: state.kycShareActive ? 0.36 : 0.22)
    }

    // MARK: - Right Pane: Seamless Liquid Glass Switcher (安全体检 | AI 分流)
    private var rightGlassBentoPane: some View {
        VStack(spacing: 10) {
            // Clean Minimal Header Bar with Liquid Glass View Switcher
            HStack(spacing: 10) {
                LiquidGlassSegmentedControl(
                    options: RightPaneTab.allCases,
                    selection: $state.rightPaneTab,
                    compact: true,
                    label: { tab in
                        if tab == .checks {
                            return state.isPlain ? "安全体检" : "全链路巡检"
                        }
                        return state.isPlain ? "AI 分流" : "AI 分流拓扑"
                    },
                    onSelect: { tab in
                        if tab == .routing {
                            state.refreshRoutingDashboard()
                        }
                    }
                )
                .frame(width: 196)

                if state.rightPaneTab == .checks && state.isScanning {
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

                if state.rightPaneTab == .checks {
                    LiquidGlassSegmentedControl(
                        options: AppState.FilterMode.allCases,
                        selection: $state.filterMode,
                        label: { filterLabel($0) }
                    )
                    .frame(width: 268)
                } else {
                    Button(action: { state.refreshRoutingDashboard() }) {
                        HStack(spacing: 5) {
                            if state.isLoadingRouting {
                                ProgressView().controlSize(.mini)
                            } else {
                                Image(systemName: "arrow.clockwise")
                                    .font(.system(size: 11, weight: .medium))
                            }
                            Text("刷新分流实况")
                                .font(.system(size: 11.5, weight: .medium))
                        }
                        .foregroundColor(.white.opacity(0.84))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5.5)
                        .background(.ultraThinMaterial, in: Capsule())
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.16), lineWidth: 0.75))
                    }
                    .buttonStyle(.plain)
                    .disabled(state.isLoadingRouting)
                }
            }
            .padding(.horizontal, 4)

            if state.rightPaneTab == .routing {
                RoutingPanelView(state: state)
                    .transition(.opacity.combined(with: .scale(scale: 0.988)))
            } else {
                // 3-Pillar Symmetrical Bento: Top 7+7 Equal-Height Row + Bottom Full-Width 4+4 Claude Shield Card
                ScrollView(showsIndicators: false) {
                    let clashItems = state.filteredItems.filter { $0.category == .clashBoost }
                    let commonItems = state.filteredItems.filter { $0.category == .commonAI }
                    let claudeItems = state.filteredItems.filter { $0.category == .claudeOnly }

                    VStack(spacing: 12) {
                        if !clashItems.isEmpty || !commonItems.isEmpty {
                            HStack(alignment: .top, spacing: 12) {
                                if !clashItems.isEmpty {
                                    groupedGlassCategoryCard(.clashBoost, items: clashItems)
                                        .frame(maxWidth: .infinity)
                                }
                                if !commonItems.isEmpty {
                                    groupedGlassCategoryCard(.commonAI, items: commonItems)
                                        .frame(maxWidth: .infinity)
                                }
                            }
                        }

                        if !claudeItems.isEmpty {
                            groupedGlassCategoryCard(.claudeOnly, items: claudeItems, twoColumns: claudeItems.count > 2)
                                .frame(maxWidth: .infinity)
                        }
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
                .transition(.opacity.combined(with: .scale(scale: 0.988)))
            }
        }
        .animation(.easeOut(duration: 0.24), value: state.rightPaneTab)
    }

    // Unified Apple Settings-Style Liquid Glass Card for each Category
    private func groupedGlassCategoryCard(_ category: CheckCategory, items: [CheckItem], twoColumns: Bool = false) -> some View {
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

            // Clean Hairline-Separated Rows (optional 2-column grid for full-width Claude Shield card)
            if twoColumns {
                let mid = (items.count + 1) / 2
                let leftSlice = Array(items.prefix(mid))
                let rightSlice = Array(items.dropFirst(mid))
                HStack(alignment: .top, spacing: 0) {
                    VStack(spacing: 0) {
                        ForEach(Array(leftSlice.enumerated()), id: \.element.id) { idx, item in
                            if idx > 0 {
                                Rectangle()
                                    .fill(Color.white.opacity(0.055))
                                    .frame(height: 0.6)
                                    .padding(.leading, 36)
                            }
                            cleanCheckRow(item)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .top)

                    Rectangle()
                        .fill(Color.white.opacity(0.07))
                        .frame(width: 0.7)
                        .padding(.vertical, 6)

                    VStack(spacing: 0) {
                        ForEach(Array(rightSlice.enumerated()), id: \.element.id) { idx, item in
                            if idx > 0 {
                                Rectangle()
                                    .fill(Color.white.opacity(0.055))
                                    .frame(height: 0.6)
                                    .padding(.leading, 36)
                            }
                            cleanCheckRow(item)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .top)
                }
                .padding(.vertical, 3)
            } else {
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

            if let upd = state.availableUpdate {
                Button(action: { state.openURL("https://ai-hydra-guard.pages.dev/") }) {
                    HStack(spacing: 4) {
                        Circle().fill(appleBlue).frame(width: 5.5, height: 5.5)
                        Text("有新版 \(upd.latestVersion)")
                            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 8.5, weight: .bold))
                    }
                    .foregroundColor(appleCyan)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(appleBlue.opacity(0.16), in: Capsule())
                    .overlay(Capsule().strokeBorder(appleCyan.opacity(0.45), lineWidth: 0.7))
                }
                .buttonStyle(.plain)
                .help("发现新版本 \(upd.latestVersion)（当前 v\(SystemEngine.appVersion)），点击前往官网下载更新")
            } else {
                Text("v\(SystemEngine.appVersion)")
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundColor(.white.opacity(0.38))
            }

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
                if hovering { NSCursor.pointingHand.set() } else { NSCursor.arrow.set() }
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

    private func stepBadge(_ num: String, color: Color) -> some View {
        Text(num)
            .font(.system(size: 10.5, weight: .bold, design: .rounded))
            .foregroundColor(.white)
            .frame(width: 18, height: 18)
            .background(Circle().fill(color.opacity(0.85)))
            .overlay(Circle().strokeBorder(Color.white.opacity(0.35), lineWidth: 0.6))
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

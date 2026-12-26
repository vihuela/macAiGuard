import SwiftUI
import AppKit

// MARK: - Wrapping Flow Layout for Domain Chips (macOS 13+ Native Layout Protocol)
struct DomainFlowLayout: Layout {
    var spacing: CGFloat = 7
    var lineSpacing: CGFloat = 7

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? 600
        var x: CGFloat = 0
        var y: CGFloat = 0
        var lineHeight: CGFloat = 0

        for sub in subviews {
            let sz = sub.sizeThatFits(.unspecified)
            if x > 0 && x + sz.width > maxWidth {
                x = 0
                y += lineHeight + lineSpacing
                lineHeight = 0
            }
            x += sz.width + spacing
            lineHeight = max(lineHeight, sz.height)
        }
        return CGSize(width: maxWidth, height: y + lineHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var lineHeight: CGFloat = 0

        for sub in subviews {
            let sz = sub.sizeThatFits(.unspecified)
            if x > bounds.minX && x + sz.width > bounds.maxX {
                x = bounds.minX
                y += lineHeight + lineSpacing
                lineHeight = 0
            }
            sub.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(sz))
            x += sz.width + spacing
            lineHeight = max(lineHeight, sz.height)
        }
    }
}

// MARK: - Animated AI Dual-Track Routing Panel (Progressive Disclosure + 3-Layer Motion)
struct RoutingPanelView: View {
    @ObservedObject var state: AppState
    @State private var hoveredAI: AIProviderID? = nil
    @State private var copiedDomain: String? = nil

    private let appleBlue   = Color(red: 0.04, green: 0.52, blue: 1.0)
    private let appleCyan   = Color(red: 0.39, green: 0.82, blue: 1.0)
    private let appleGreen  = Color(red: 0.19, green: 0.82, blue: 0.35)
    private let appleOrange = Color(red: 1.00, green: 0.62, blue: 0.04)
    private let appleRed    = Color(red: 1.00, green: 0.27, blue: 0.23)

    private var focusedAI: AIProviderID? {
        state.selectedAI ?? hoveredAI
    }

    var body: some View {
        VStack(spacing: 11) {
            if let snap = state.routingSnapshot {
                // HERO: Dual-Track Animated Routing Topology (First Visual — zero domain clutter!)
                topologyGlassCard(snap)

                // SECOND VISUAL (Progressive Disclosure): Springs open ONLY when user clicks an AI card!
                if let selID = state.selectedAI,
                   let track = snap.tracks.first(where: { $0.id == selID }) {
                    domainDetailDrawer(track: track, snap: snap)
                        .transition(
                            .asymmetric(
                                insertion: .move(edge: .bottom).combined(with: .opacity).combined(with: .scale(scale: 0.985, anchor: .top)),
                                removal: .move(edge: .bottom).combined(with: .opacity)
                            )
                        )
                } else {
                    // Serene First-Visual Bottom Strip: Quick Hint + Any-Domain Route Probe
                    quickProbeStrip(snap)
                        .transition(.opacity.combined(with: .scale(scale: 0.99)))
                }
            } else {
                VStack(spacing: 12) {
                    ProgressView().controlSize(.regular)
                    Text(state.isPlain ? "正在读取各 AI 的实时分流线路与域名名单..." : "正在加载 MetaCubeX 分流拓扑与 Clash 活跃连接...")
                        .font(.system(size: 12.5))
                        .foregroundColor(.white.opacity(0.65))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .liquidGlass(cornerRadius: 18)
            }
        }
        .animation(.spring(response: 0.34, dampingFraction: 0.86), value: state.selectedAI)
        .onAppear {
            if state.routingSnapshot == nil {
                state.refreshRoutingDashboard()
            }
        }
    }

    // MARK: - Hero Dual-Track Live Topology Canvas
    private func topologyGlassCard(_ snap: RoutingDashboardSnapshot) -> some View {
        let isCompact = (state.selectedAI != nil)
        let cardHeight: CGFloat = isCompact ? 268 : 498

        return VStack(alignment: .leading, spacing: 10) {
            // Card Header
            HStack(spacing: 8) {
                Image(systemName: "point.3.filled.connected.trianglepath.dotted")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(appleCyan)
                Text(state.isPlain ? "双轨实时分流全景" : "AI 双轨分流拓扑（MetaCubeX + Fail-Closed）")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white.opacity(0.92))

                Spacer()

                if snap.totalActiveAIConns > 0 {
                    HStack(spacing: 5) {
                        BreathingDot(color: appleGreen, size: 6.5)
                        Text("\(snap.totalActiveAIConns) 条 AI 连接活跃中")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(appleGreen.opacity(0.95))
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3.5)
                    .background(appleGreen.opacity(0.10), in: Capsule())
                    .overlay(Capsule().strokeBorder(appleGreen.opacity(0.28), lineWidth: 0.65))
                }

                Text(state.isPlain ? "更新于 \(snap.updatedAt)" : "sync \(snap.updatedAt)")
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundColor(.white.opacity(0.42))
            }

            // Interactive 3-Column Topology Diagram with Live Cubic Bezier Light Streams
            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                let leftColW: CGFloat = min(250, max(206, w * 0.30))
                let rightColW: CGFloat = min(244, max(200, w * 0.29))
                let hubCenterX: CGFloat = leftColW + (w - leftColW - rightColW) * 0.50

                // Vertical Y centers for the 3 AI cards + 1 Daily baseline card
                let aiSectionH = h * 0.76
                let rowStep = aiSectionH / 3.0
                let yOpenAI = rowStep * 0.5
                let yClaude = rowStep * 1.5
                let yGemini = rowStep * 2.5
                let yDaily  = aiSectionH + (h - aiSectionH) * 0.54
                let aiHubY  = yClaude

                ZStack {
                    // LAYER 1 (Ambient + Primary): Smooth 30fps Bezier Flow Streams
                    TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
                        let t = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600.0)
                        Canvas { ctx, size in
                            let startX = leftColW + 2
                            let rightStartX = w - rightColW - 2
                            let hubHalfW: CGFloat = 54
                            let hubLeftX = hubCenterX - hubHalfW
                            let hubRightX = hubCenterX + hubHalfW

                            let ys: [(AIProviderID, CGFloat)] = [
                                (.openai, yOpenAI),
                                (.anthropic, yClaude),
                                (.gemini, yGemini)
                            ]

                            // 1. Draw the 3 AI input curves -> Central Fail-Closed Hub
                            for (idx, pair) in ys.enumerated() {
                                let pid = pair.0
                                let y0 = pair.1
                                let track = snap.tracks.first(where: { $0.id == pid })
                                let active = track?.routeActive ?? false
                                let isFocused = (focusedAI == nil || focusedAI == pid)
                                let isSelected = (state.selectedAI == pid)

                                let p0 = CGPoint(x: startX, y: y0)
                                let p3 = CGPoint(x: hubLeftX, y: aiHubY)
                                let dx = (p3.x - p0.x) * 0.52
                                let c1 = CGPoint(x: p0.x + dx, y: p0.y)
                                let c2 = CGPoint(x: p3.x - dx, y: p3.y)

                                var path = Path()
                                path.move(to: p0)
                                path.addCurve(to: p3, control1: c1, control2: c2)

                                let baseColor: Color = active ? pid.accentColor : appleRed
                                let lineOpacity: Double = isSelected ? 0.85 : (isFocused ? 0.52 : 0.14)
                                let lineWidth: CGFloat = isSelected ? 2.4 : (isFocused ? 1.5 : 1.0)

                                if active {
                                    ctx.stroke(path, with: .color(baseColor.opacity(lineOpacity)), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                                    // Flowing glowing packets along cubic Bezier
                                    let speed = isSelected ? 0.42 : 0.28
                                    let packetCount = isSelected ? 3 : 2
                                    for k in 0..<packetCount {
                                        let u = (t * speed + Double(idx) * 0.31 + Double(k) / Double(packetCount)).truncatingRemainder(dividingBy: 1.0)
                                        let pt = cubicBezierPoint(p0: p0, c1: c1, c2: c2, p3: p3, t: CGFloat(u))
                                        let edgeFade = sin(u * Double.pi)
                                        let alpha = edgeFade * (isFocused ? 0.95 : 0.22)
                                        let r: CGFloat = isSelected ? 3.8 : 2.8
                                        ctx.fill(Path(ellipseIn: CGRect(x: pt.x - r * 2.2, y: pt.y - r * 2.2, width: r * 4.4, height: r * 4.4)),
                                                 with: .color(baseColor.opacity(alpha * 0.26)))
                                        ctx.fill(Path(ellipseIn: CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2)),
                                                 with: .color(Color.white.opacity(alpha)))
                                    }
                                } else {
                                    ctx.stroke(path, with: .color(appleRed.opacity(0.45)), style: StrokeStyle(lineWidth: 1.2, dash: [4, 4]))
                                }
                            }

                            // 2. Draw Central Hub -> Right AI Exit Node
                            let outP0 = CGPoint(x: hubRightX, y: aiHubY)
                            let outP3 = CGPoint(x: rightStartX, y: aiHubY)
                            var outPath = Path()
                            outPath.move(to: outP0)
                            outPath.addLine(to: outP3)

                            let trunkColor: Color = focusedAI?.accentColor ?? appleCyan
                            ctx.stroke(outPath, with: .color(trunkColor.opacity(snap.clashOnline ? 0.65 : 0.35)), style: StrokeStyle(lineWidth: focusedAI != nil ? 2.4 : 1.8, lineCap: .round))
                            if snap.clashOnline {
                                for k in 0..<2 {
                                    let u = (t * 0.45 + Double(k) * 0.5).truncatingRemainder(dividingBy: 1.0)
                                    let px = outP0.x + (outP3.x - outP0.x) * CGFloat(u)
                                    let py = aiHubY
                                    let alpha = sin(u * Double.pi) * 0.92
                                    ctx.fill(Path(ellipseIn: CGRect(x: px - 6, y: py - 6, width: 12, height: 12)), with: .color(trunkColor.opacity(alpha * 0.30)))
                                    ctx.fill(Path(ellipseIn: CGRect(x: px - 3, y: py - 3, width: 6, height: 6)), with: .color(Color.white.opacity(alpha)))
                                }
                            }

                            // 3. Draw Separate Bottom Daily Traffic Rail (visualizes Dual-Track Isolation!)
                            let dP0 = CGPoint(x: startX, y: yDaily)
                            let dP3 = CGPoint(x: rightStartX, y: yDaily)
                            var dPath = Path()
                            dPath.move(to: dP0)
                            dPath.addLine(to: dP3)
                            let dailyDim: Double = (state.selectedAI != nil) ? 0.16 : 0.30
                            ctx.stroke(dPath, with: .color(Color.white.opacity(dailyDim)), style: StrokeStyle(lineWidth: 1.2, dash: [5, 4]))
                            if snap.clashOnline {
                                let u = (t * 0.18).truncatingRemainder(dividingBy: 1.0)
                                let px = dP0.x + (dP3.x - dP0.x) * CGFloat(u)
                                let alpha = sin(u * Double.pi) * (state.selectedAI != nil ? 0.25 : 0.65)
                                ctx.fill(Path(ellipseIn: CGRect(x: px - 2.3, y: yDaily - 2.3, width: 4.6, height: 4.6)), with: .color(Color.white.opacity(alpha)))
                            }
                        }
                    }

                    // LAYER 2: Left Column — Exact pixel-aligned Y positioning matching Bezier endpoints!
                    ForEach(snap.tracks) { track in
                        let yPos: CGFloat = {
                            switch track.id {
                            case .openai:    return yOpenAI
                            case .anthropic: return yClaude
                            case .gemini:    return yGemini
                            }
                        }()
                        aiTrackCard(track, compact: isCompact)
                            .frame(width: leftColW)
                            .position(x: leftColW / 2, y: yPos)
                    }

                    dailyTrackPill(compact: isCompact)
                        .frame(width: leftColW)
                        .position(x: leftColW / 2, y: yDaily)

                    // LAYER 3: Center AI Policy Shield Hub
                    centerShieldHub(snap, compact: isCompact)
                        .position(x: hubCenterX, y: aiHubY)

                    // LAYER 4: Right Column — AI Exit Card + Daily Airport Exit Card
                    rightAIExitCard(snap, compact: isCompact)
                        .frame(width: rightColW)
                        .position(x: w - rightColW / 2, y: aiHubY)

                    rightDailyExitCard(snap, compact: isCompact)
                        .frame(width: rightColW)
                        .position(x: w - rightColW / 2, y: yDaily)
                }
            }
            .frame(height: cardHeight - 36)
        }
        .padding(14)
        .liquidGlass(cornerRadius: 18, tint: focusedAI?.accentColor ?? appleCyan, tintOpacity: 0.032, highlightOpacity: 0.24)
    }

    // Individual AI Track Card (Interactive, Hover Lift, Progressive Disclosure Trigger!)
    private func aiTrackCard(_ track: AIRoutingTrack, compact: Bool) -> some View {
        let isSelected = (state.selectedAI == track.id)
        let isHovered = (hoveredAI == track.id)
        let isDimmed = (state.selectedAI != nil && !isSelected)
        let totalRules = track.allDomains.count

        return Button {
            withAnimation(.spring(response: 0.34, dampingFraction: 0.85)) {
                if state.selectedAI == track.id {
                    state.selectedAI = nil
                    state.domainSearch = ""
                } else {
                    state.selectedAI = track.id
                    state.domainSearch = ""
                }
            }
        } label: {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(track.id.accentColor.opacity(isSelected ? 0.26 : 0.14))
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .strokeBorder(track.id.accentColor.opacity(isSelected ? 0.72 : 0.32), lineWidth: 0.8)
                        )
                    Image(systemName: track.id.icon)
                        .font(.system(size: compact ? 12.5 : 14, weight: .semibold))
                        .foregroundColor(track.id.accentColor)
                }
                .frame(width: compact ? 28 : 34, height: compact ? 28 : 34)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Text(track.id.displayName)
                            .font(.system(size: compact ? 11.8 : 12.5, weight: .semibold))
                            .foregroundColor(.white.opacity(0.95))
                            .lineLimit(1)
                        if !track.activeHosts.isEmpty {
                            BreathingDot(color: appleGreen, size: 5.5)
                        }
                    }
                    HStack(spacing: 5) {
                        Text("\(totalRules) 域名")
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundColor(track.id.accentColor.opacity(0.92))
                        if let probe = track.probe {
                            Text(probe.label)
                                .font(.system(size: 9.2, weight: .semibold))
                                .foregroundColor(probe.ok ? appleGreen : appleOrange)
                                .padding(.horizontal, 5.5)
                                .padding(.vertical, 1.5)
                                .background((probe.ok ? appleGreen : appleOrange).opacity(0.13), in: Capsule())
                                .lineLimit(1)
                                .help(probe.detail)
                        } else if !compact {
                            Text("· \(track.id.plainSubtitle)")
                                .font(.system(size: 10))
                                .foregroundColor(.white.opacity(0.48))
                                .lineLimit(1)
                        }
                    }
                }

                Spacer(minLength: 4)

                Image(systemName: isSelected ? "chevron.down" : "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(isSelected ? track.id.accentColor : .white.opacity(isHovered ? 0.78 : 0.35))
            }
            .padding(.horizontal, 11)
            .padding(.vertical, compact ? 7 : 11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(track.id.accentColor.opacity(isSelected ? 0.14 : (isHovered ? 0.08 : 0.02)))
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .strokeBorder(
                        isSelected ? track.id.accentColor.opacity(0.75) : Color.white.opacity(isHovered ? 0.30 : 0.13),
                        lineWidth: isSelected ? 1.15 : 0.75
                    )
            )
            .shadow(color: isSelected ? track.id.accentColor.opacity(0.24) : .black.opacity(0.18), radius: isSelected ? 10 : 5, y: 3)
            .scaleEffect(isHovered && !isSelected ? 1.015 : 1.0)
            .opacity(isDimmed ? 0.48 : 1.0)
            .animation(.easeOut(duration: 0.15), value: isHovered)
            .animation(.easeOut(duration: 0.22), value: isDimmed)
        }
        .buttonStyle(.plain)
        .onHover { h in
            hoveredAI = h ? track.id : (hoveredAI == track.id ? nil : hoveredAI)
            if h { NSCursor.pointingHand.set() } else { NSCursor.arrow.set() }
        }
        .help(isSelected ? "再次点击收起域名列表" : "点击展开查看 \(track.id.shortName) 的全部 \(totalRules) 个分流域名与兜底规则")
    }

    private func dailyTrackPill(compact: Bool) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "safari")
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(.white.opacity(0.48))
            VStack(alignment: .leading, spacing: 1) {
                Text(state.isPlain ? "日常网页 / 视频流量" : "日常代理流量（非 AI）")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.white.opacity(0.68))
                if !compact {
                    Text("自动分流隔离 · 不消耗独享流量")
                        .font(.system(size: 9.8))
                        .foregroundColor(.white.opacity(0.40))
                }
            }
            Spacer()
        }
        .padding(.horizontal, 11)
        .padding(.vertical, compact ? 6 : 9)
        .background(Color.white.opacity(0.03), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(Color.white.opacity(0.08), lineWidth: 0.7))
        .opacity(state.selectedAI != nil ? 0.45 : 0.90)
    }

    private func centerShieldHub(_ snap: RoutingDashboardSnapshot, compact: Bool) -> some View {
        let color = focusedAI?.accentColor ?? appleCyan
        return VStack(spacing: 3) {
            ZStack {
                Circle()
                    .fill(color.opacity(0.16))
                    .frame(width: compact ? 34 : 42, height: compact ? 34 : 42)
                Image(systemName: snap.aiExitFailClosed ? "lock.shield.fill" : "shield.lefthalf.filled")
                    .font(.system(size: compact ? 15 : 18, weight: .semibold))
                    .foregroundStyle(LinearGradient(colors: [color, appleBlue], startPoint: .top, endPoint: .bottom))
            }
            Text("AI 专线组")
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(.white.opacity(0.92))
            Text(snap.aiExitFailClosed ? "断线自动拦截" : "规则分流")
                .font(.system(size: 9, weight: .medium))
                .foregroundColor(snap.aiExitFailClosed ? appleGreen.opacity(0.90) : appleOrange)
        }
        .frame(width: 106, height: compact ? 74 : 88)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(
                    LinearGradient(colors: [color.opacity(0.60), Color.white.opacity(0.12)], startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: 0.9
                )
        )
        .shadow(color: color.opacity(0.22), radius: 12, y: 4)
    }

    private func rightAIExitCard(_ snap: RoutingDashboardSnapshot, compact: Bool) -> some View {
        let rep = snap.aiExitIsDedicated ? state.ipReport : state.vpnSnapshot?.report
        return VStack(alignment: .leading, spacing: compact ? 5 : 8) {
            HStack(spacing: 6) {
                Circle()
                    .fill(snap.clashOnline ? appleGreen : appleRed)
                    .frame(width: 6.5, height: 6.5)
                Text(snap.aiExitIsDedicated ? (state.isPlain ? "独享静态宽带出口" : "独享住宅出口") : "当前 VPN AI 出口")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(.white.opacity(0.65))
                Spacer()
                if let r = rep {
                    Text("\(r.grade)级 · \(r.purityScore)")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(r.gradeColor)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(r.gradeColor.opacity(0.14), in: Capsule())
                }
            }

            Text(snap.aiExitName)
                .font(.system(size: compact ? 11.5 : 12.2, weight: .semibold))
                .foregroundColor(.white.opacity(0.95))
                .lineLimit(1)
                .truncationMode(.tail)

            if let r = rep {
                SpoilerValue(
                    text: r.ip,
                    isRevealed: state.isRevealed("routing_exit_ip"),
                    font: .system(size: 11, weight: .medium, design: .monospaced),
                    color: appleCyan,
                    onTap: { state.toggleReveal("routing_exit_ip") }
                )
                if !compact {
                    Text("\(PlainCopy.friendlyCountry(r.countryCode, fallback: r.country)) · \(r.city)")
                        .font(.system(size: 10.2))
                        .foregroundColor(.white.opacity(0.52))
                        .lineLimit(1)
                }
            }
        }
        .padding(compact ? 10 : 12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(
                    LinearGradient(colors: [appleGreen.opacity(0.45), Color.white.opacity(0.10)], startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: 0.9
                )
        )
        .shadow(color: .black.opacity(0.22), radius: 10, y: 4)
    }

    private func rightDailyExitCard(_ snap: RoutingDashboardSnapshot, compact: Bool) -> some View {
        HStack(spacing: 7) {
            Circle().fill(Color.white.opacity(0.38)).frame(width: 5.5, height: 5.5)
            VStack(alignment: .leading, spacing: 1) {
                Text(snap.dailyExitName)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.white.opacity(0.80))
                    .lineLimit(1)
                if !compact {
                    Text("原有机场通道")
                        .font(.system(size: 9.5))
                        .foregroundColor(.white.opacity(0.42))
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, compact ? 6 : 9)
        .background(Color.white.opacity(0.03), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(Color.white.opacity(0.09), lineWidth: 0.7))
        .opacity(state.selectedAI != nil ? 0.45 : 0.92)
    }

    // MARK: - First-Visual Bottom Strip: Gentle Hint + Any-Domain Route Probe
    private func quickProbeStrip(_ snap: RoutingDashboardSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: "hand.tap.fill")
                    .font(.system(size: 12))
                    .foregroundColor(appleCyan.opacity(0.85))
                Text(state.isPlain ? "点击上方任意 AI 卡片，展开查看该通道的全部真实分流域名与兜底规则" : "点击左侧任意 AI 轨道展开 MetaCubeX 域名清单与本机兜底规则")
                    .font(.system(size: 11.8))
                    .foregroundColor(.white.opacity(0.72))
                    .lineLimit(1)

                Spacer(minLength: 8)

                // Compact Any-Domain Route Probe Input
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.45))
                    TextField("输入任意域名测去向（如 claude.ai）", text: $state.quickProbeInput)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11.5, design: .monospaced))
                        .frame(width: 215)
                        .onSubmit { state.runQuickDomainProbe() }
                    if !state.quickProbeInput.isEmpty {
                        Button("测去向") { state.runQuickDomainProbe() }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.mini)
                            .tint(appleBlue)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Color.black.opacity(0.24), in: Capsule())
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 0.75))
            }

            if let res = state.quickProbeResult {
                HStack(spacing: 8) {
                    Circle().fill(res.accent).frame(width: 6.5, height: 6.5)
                    Text(res.domain)
                        .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                        .foregroundColor(.white)
                    Image(systemName: "arrow.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.white.opacity(0.45))
                    Text(res.routeTitle)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(res.accent)
                    Text("（出口：\(res.exitTarget) · \(res.matchedRule)）")
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.60))
                        .lineLimit(1)
                    Spacer()
                    Button(action: {
                        withAnimation(.easeOut(duration: 0.16)) {
                            state.quickProbeResult = nil
                            state.quickProbeInput = ""
                        }
                    }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(.white.opacity(0.45))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(res.accent.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(res.accent.opacity(0.30), lineWidth: 0.75))
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .liquidGlass(cornerRadius: 16, tint: .white, tintOpacity: 0.025, highlightOpacity: 0.18, shadowRadius: 8)
    }

    // MARK: - Second Visual: Progressive-Disclosure Domain & Rule Drawer
    private func domainDetailDrawer(track: AIRoutingTrack, snap: RoutingDashboardSnapshot) -> some View {
        let query = state.domainSearch.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let filteredOfficial = query.isEmpty ? track.domains : track.domains.filter { $0.contains(query) }
        let filteredExtra = query.isEmpty ? track.extraDomains : track.extraDomains.filter { $0.contains(query) }

        return VStack(alignment: .leading, spacing: 10) {
            // Drawer Header
            HStack(spacing: 8) {
                Image(systemName: track.id.icon)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(track.id.accentColor)
                Text("\(track.id.displayName) 分流域名")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white)

                Text("→ \(snap.aiExitName)")
                    .font(.system(size: 10.8, weight: .medium))
                    .foregroundColor(track.id.accentColor.opacity(0.95))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2.5)
                    .background(track.id.accentColor.opacity(0.13), in: Capsule())
                    .lineLimit(1)

                Spacer()

                // Inline domain search filter
                HStack(spacing: 5) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 10.5))
                        .foregroundColor(.white.opacity(0.45))
                    TextField("筛选域名...", text: $state.domainSearch)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11.2, design: .monospaced))
                        .frame(width: 135)
                    if !state.domainSearch.isEmpty {
                        Button(action: { state.domainSearch = "" }) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 10.5))
                                .foregroundColor(.white.opacity(0.45))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(Color.black.opacity(0.24), in: Capsule())
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 0.7))

                Button {
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
                        state.selectedAI = nil
                        state.domainSearch = ""
                    }
                } label: {
                    HStack(spacing: 3) {
                        Text("收起")
                        Image(systemName: "chevron.up")
                    }
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.white.opacity(0.75))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Color.white.opacity(0.08), in: Capsule())
                }
                .buttonStyle(.plain)
            }

            Rectangle().fill(Color.white.opacity(0.07)).frame(height: 0.65)

            // Domain Pills with Micro-Cascade Staggered Entrance
            ScrollView(showsIndicators: true) {
                VStack(alignment: .leading, spacing: 10) {
                    if !filteredOfficial.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 6) {
                                Text(state.isPlain ? "官网域名名单（每日自动更新 · 共 \(filteredOfficial.count) 条）" : "MetaCubeX \(track.id.ruleSetKey).mrs（\(filteredOfficial.count) 条）")
                                    .font(.system(size: 10.5, weight: .medium))
                                    .foregroundColor(.white.opacity(0.50))
                                if !track.activeHosts.isEmpty {
                                    Text("· 绿点表示此刻正在通讯")
                                        .font(.system(size: 10))
                                        .foregroundColor(appleGreen.opacity(0.85))
                                }
                            }
                            DomainFlowLayout(spacing: 6, lineSpacing: 6) {
                                ForEach(Array(filteredOfficial.enumerated()), id: \.element) { idx, domain in
                                    let isLive = track.activeHosts.contains(where: { SystemEngine.hostMatchesDomain($0, domain: domain) })
                                    DomainPillView(
                                        domain: domain,
                                        accent: track.id.accentColor,
                                        isLive: isLive,
                                        isCopied: copiedDomain == domain,
                                        delayIndex: min(idx, 12),
                                        onTap: { copyDomainWithFeedback(domain) }
                                    )
                                }
                            }
                        }
                    }

                    if !filteredExtra.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(state.isPlain ? "本机补充防漏域名（身份验证 / 隐藏接口）" : "本机 Script.js 兜底域名")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundColor(.white.opacity(0.50))
                            DomainFlowLayout(spacing: 6, lineSpacing: 6) {
                                ForEach(Array(filteredExtra.enumerated()), id: \.element) { idx, domain in
                                    let isLive = track.activeHosts.contains(where: { SystemEngine.hostMatchesDomain($0, domain: domain) })
                                    DomainPillView(
                                        domain: domain,
                                        accent: appleCyan,
                                        isLive: isLive,
                                        isCopied: copiedDomain == domain,
                                        delayIndex: min(idx, 6),
                                        onTap: { copyDomainWithFeedback(domain) }
                                    )
                                }
                            }
                        }
                    }

                    if filteredOfficial.isEmpty && filteredExtra.isEmpty {
                        HStack(spacing: 8) {
                            Text("当前名单中未找到「\(state.domainSearch)」")
                                .font(.system(size: 11.5))
                                .foregroundColor(.white.opacity(0.55))
                            Button("测该域名去向") {
                                state.quickProbeInput = state.domainSearch
                                state.runQuickDomainProbe()
                                withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
                                    state.selectedAI = nil
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.mini)
                            .tint(appleBlue)
                        }
                        .padding(.vertical, 12)
                    }
                }
                .padding(.bottom, 4)
            }

            // Compact Footer Strip: Local Fallback Rules (Processes / CIDRs / QUIC / WebRTC)
            HStack(spacing: 6) {
                if !track.processes.isEmpty {
                    ruleMetaTag("进程兜底：\(track.processes.joined(separator: ", "))", color: track.id.accentColor)
                }
                if !track.ipCidrs.isEmpty {
                    ruleMetaTag("官方 IP 段：\(track.ipCidrs.count) 条", color: appleCyan)
                }
                if track.quicBlocked {
                    ruleMetaTag("QUIC 回落已开", color: appleGreen)
                }
                if track.stunBlocked {
                    ruleMetaTag("WebRTC 精准防漏", color: appleGreen)
                }
                if track.iCloudRelayBlocked {
                    ruleMetaTag("iCloud 中转已拦", color: appleCyan)
                }
                Spacer(minLength: 0)
            }
        }
        .padding(14)
        .frame(maxHeight: .infinity)
        .liquidGlass(cornerRadius: 18, tint: track.id.accentColor, tintOpacity: 0.04, highlightOpacity: 0.28)
    }

    private func ruleMetaTag(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .medium, design: .monospaced))
            .foregroundColor(color.opacity(0.92))
            .padding(.horizontal, 7.5)
            .padding(.vertical, 3)
            .background(color.opacity(0.11), in: Capsule())
            .overlay(Capsule().strokeBorder(color.opacity(0.24), lineWidth: 0.6))
            .lineLimit(1)
    }

    private func copyDomainWithFeedback(_ domain: String) {
        state.copyText(domain, label: "域名 \(domain)")
        withAnimation(.spring(response: 0.22, dampingFraction: 0.78)) {
            copiedDomain = domain
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) {
            if copiedDomain == domain {
                withAnimation(.easeOut(duration: 0.2)) {
                    copiedDomain = nil
                }
            }
        }
    }

    private func cubicBezierPoint(p0: CGPoint, c1: CGPoint, c2: CGPoint, p3: CGPoint, t: CGFloat) -> CGPoint {
        let u = 1 - t
        let tt = t * t
        let uu = u * u
        let uuu = uu * u
        let ttt = tt * t
        let x = uuu * p0.x + 3 * uu * t * c1.x + 3 * u * tt * c2.x + ttt * p3.x
        let y = uuu * p0.y + 3 * uu * t * c1.y + 3 * u * tt * c2.y + ttt * p3.y
        return CGPoint(x: x, y: y)
    }
}

// MARK: - Ambient Breathing Dot (Sine-eased, calm Apple pulse)
struct BreathingDot: View {
    let color: Color
    var size: CGFloat = 6
    @State private var pulse = false

    var body: some View {
        ZStack {
            Circle()
                .fill(color.opacity(pulse ? 0.12 : 0.42))
                .frame(width: size * 2.1, height: size * 2.1)
                .scaleEffect(pulse ? 1.25 : 0.82)
            Circle()
                .fill(color)
                .frame(width: size, height: size)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }
}

// MARK: - Staggered Liquid Glass Domain Chip (Micro-Cascade + Tactile Hover + Copy Feedback)
struct DomainPillView: View {
    let domain: String
    let accent: Color
    let isLive: Bool
    let isCopied: Bool
    let delayIndex: Int
    let onTap: () -> Void

    @State private var appeared = false
    @State private var hovered = false

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 5) {
                if isLive {
                    BreathingDot(color: Color(red: 0.19, green: 0.82, blue: 0.35), size: 5)
                }
                Text(isCopied ? "已复制 ✓" : domain)
                    .font(.system(size: 11, weight: isLive || isCopied ? .semibold : .medium, design: .monospaced))
                    .foregroundColor(isCopied ? Color(red: 0.19, green: 0.82, blue: 0.35) : (isLive ? .white : .white.opacity(0.84)))
            }
            .padding(.horizontal, 9.5)
            .padding(.vertical, 4.5)
            .background(
                Capsule()
                    .fill(isCopied ? Color(red: 0.19, green: 0.82, blue: 0.35).opacity(0.16) : (isLive ? accent.opacity(0.18) : Color.white.opacity(hovered ? 0.10 : 0.05)))
            )
            .overlay(
                Capsule()
                    .strokeBorder(
                        isCopied ? Color(red: 0.19, green: 0.82, blue: 0.35).opacity(0.55) : (isLive ? accent.opacity(0.55) : Color.white.opacity(hovered ? 0.28 : 0.12)),
                        lineWidth: 0.7
                    )
            )
            .scaleEffect(hovered ? 1.03 : 1.0)
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : 7)
        }
        .buttonStyle(.plain)
        .onHover { h in
            withAnimation(.easeOut(duration: 0.10)) { hovered = h }
            if h { NSCursor.pointingHand.set() } else { NSCursor.arrow.set() }
        }
        .onAppear {
            let delay = Double(delayIndex) * 0.018 // 18ms micro-cascade (<220ms total budget!)
            withAnimation(.easeOut(duration: 0.22).delay(delay)) {
                appeared = true
            }
        }
        .help("点击复制 \(domain)")
    }
}

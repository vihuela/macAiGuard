import SwiftUI

struct ContentView: View {
    @StateObject private var state = AppState()

    private let bgDark = Color(red: 0.043, green: 0.067, blue: 0.125)
    private let cardBg = Color(red: 0.075, green: 0.110, blue: 0.188)
    private let borderSubtle = Color.white.opacity(0.10)

    var body: some View {
        VStack(spacing: 0) {
            topHeaderBar
            Divider().background(Color.white.opacity(0.08))

            HStack(spacing: 0) {
                leftSidebar
                    .frame(width: 360)
                    .background(Color(red: 0.055, green: 0.082, blue: 0.149))

                Divider().background(Color.white.opacity(0.08))

                rightChecklistPane
            }

            Divider().background(Color.white.opacity(0.08))
            bottomStatusBanner
        }
        .background(bgDark)
        .preferredColorScheme(.dark)
        .frame(minWidth: 1040, minHeight: 740)
        .onAppear {
            state.bootstrap()
        }
    }

    // MARK: - Top Header
    private var topHeaderBar: some View {
        HStack(spacing: 14) {
            // Brand Logo Badge
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.13, green: 0.83, blue: 0.93).opacity(0.22),
                                     Color(red: 0.51, green: 0.55, blue: 0.97).opacity(0.22)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Color(red: 0.22, green: 0.74, blue: 0.97).opacity(0.45), lineWidth: 1)
                    )
                Image(systemName: "shield.checkered")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Color(red: 0.22, green: 0.74, blue: 0.97), Color(red: 0.20, green: 0.83, blue: 0.60)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        )
                    )
            }
            .frame(width: 40, height: 40)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text("AI Hydra Guard")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(.white)
                    Text("AI 九头蛇守卫")
                        .font(.system(size: 12, weight: .semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(Color(red: 0.22, green: 0.74, blue: 0.97).opacity(0.16))
                        .foregroundColor(Color(red: 0.49, green: 0.83, blue: 0.99))
                        .clipShape(Capsule())
                }
                Text("GPT · Gemini · Claude 独享住宅专线 + 双层硬熔断一键巡检配置工具")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
            }

            Spacer()

            // Health Summary Pill
            if !state.items.isEmpty {
                HStack(spacing: 8) {
                    Circle()
                        .fill(state.failCount == 0 ? CheckStatus.pass.color : CheckStatus.fail.color)
                        .frame(width: 9, height: 9)
                    if state.failCount == 0 && state.warnCount == 0 {
                        Text("\(state.passCount)/\(state.items.count) 全部绿灯")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(CheckStatus.pass.color)
                    } else {
                        Text("\(state.passCount)/\(state.items.count) 通过 · \(state.failCount) 项报红")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(state.failCount > 0 ? CheckStatus.fail.color : CheckStatus.warn.color)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color.white.opacity(0.06))
                .overlay(Capsule().stroke(Color.white.opacity(0.12), lineWidth: 1))
                .clipShape(Capsule())
            }

            Button(action: { state.runFullScan() }) {
                HStack(spacing: 6) {
                    if state.isScanning {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: "arrow.clockwise")
                    }
                    Text("重新全量自检")
                }
                .font(.system(size: 12.5, weight: .semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color(red: 0.15, green: 0.48, blue: 0.85))
            .disabled(state.isScanning || state.isApplying)

            if !state.backups.isEmpty {
                Button(action: { state.restoreBackup() }) {
                    Label("还原备份", systemImage: "arrow.uturn.backward")
                        .font(.system(size: 12.5, weight: .medium))
                }
                .buttonStyle(.bordered)
                .disabled(state.isApplying)
                .help("还原最近一次备份（\(state.backups.first ?? "")）")
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(Color(red: 0.055, green: 0.082, blue: 0.149))
    }

    // MARK: - Left Sidebar (ISP Input + One-Click Apply + Manual Guide)
    private var leftSidebar: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // Quick Paste Card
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

                // ISP Config Form
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label("静态住宅代理配置", systemImage: "network")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.white)
                        Spacer()
                        if !state.config.server.isEmpty {
                            Text("已识别")
                                .font(.system(size: 10.5, weight: .bold))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(CheckStatus.pass.color.opacity(0.18))
                                .foregroundColor(CheckStatus.pass.color)
                                .clipShape(Capsule())
                        }
                    }

                    labeledField("静态住宅 IP") {
                        HStack(spacing: 6) {
                            TextField("例如 169.128.x.x", text: $state.config.server)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(size: 12.5, design: .monospaced))
                            Button("查地区") { state.lookupGeo() }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                        }
                    }

                    if let geo = state.geoInfo {
                        HStack(spacing: 6) {
                            Image(systemName: geo.isCleanResidential ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                                .foregroundColor(geo.isCleanResidential ? CheckStatus.pass.color : CheckStatus.warn.color)
                            Text(geo.summaryLine)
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
                        TextField("输入代理用户名", text: $state.config.username)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 12.5, design: .monospaced))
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
                }
                .padding(14)
                .background(cardBg)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(borderSubtle, lineWidth: 1))
                .cornerRadius(12)

                // Manual Isolation & Red Lines Card
                VStack(alignment: .leading, spacing: 9) {
                    Label("手动隔离 2 步与四条红线", systemImage: "hand.raised.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(Color(red: 0.99, green: 0.73, blue: 0.45))

                    VStack(alignment: .leading, spacing: 6) {
                        Text("1. RoxyBrowser 隐私浏览器：新建独立窗口，代理填 SOCKS5 127.0.0.1:\(state.config.clashPort)，时区自定义 \(state.config.timezone)，禁定位与 WebRTC。")
                        Text("2. 首次 CLI 授权：绝不在主力 Chrome 授权！复制下方命令在终端运行，把输出的链接粘进 RoxyBrowser 点 Authorize：")
                    }
                    .font(.system(size: 11.5))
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
                    .padding(8)
                    .background(Color.black.opacity(0.35))
                    .cornerRadius(8)

                    Divider().background(Color.white.opacity(0.08))

                    VStack(alignment: .leading, spacing: 4) {
                        Text("• Clash 顶部永远保持「规则模式」，切地区只改 Proxies")
                        Text("• 住宅出口严禁切 IPRoyal HTTP 12323")
                        Text("• 别乱领 Claude 官方送的免费额度（「鸡蛋」）")
                        Text("• 主力 Chrome 永不登录 Claude，绝不共 IP 帮他人注册")
                    }
                    .font(.system(size: 11))
                    .foregroundColor(Color.white.opacity(0.72))
                }
                .padding(14)
                .background(Color(red: 0.12, green: 0.09, blue: 0.11))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(red: 0.97, green: 0.45, blue: 0.32).opacity(0.32), lineWidth: 1))
                .cornerRadius(12)
            }
            .padding(14)
        }
    }

    // MARK: - Right Checklist Pane
    private var rightChecklistPane: some View {
        VStack(spacing: 0) {
            // Filter bar
            HStack(spacing: 10) {
                Text("全链路防封与性能逐项巡检")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.white)
                Spacer()
                Picker("", selection: $state.filterMode) {
                    ForEach(AppState.FilterMode.allCases) { mode in
                        Text(filterLabel(mode)).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 260)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16) {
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
                .padding(.horizontal, 18)
                .padding(.bottom, 20)
            }
        }
    }

    private func categorySection(_ category: CheckCategory, items: [CheckItem]) -> some View {
        let passedInCat = items.filter { $0.status == .pass }.count
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: category.icon)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(Color(red: 0.22, green: 0.74, blue: 0.97))
                Text(category.rawValue)
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(Color(red: 0.89, green: 0.93, blue: 0.98))
                Spacer()
                Text("\(passedInCat)/\(items.count) 通过")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(passedInCat == items.count ? CheckStatus.pass.color : .secondary)
            }

            VStack(spacing: 8) {
                ForEach(items) { item in
                    checkRow(item)
                }
            }
        }
    }

    private func checkRow(_ item: CheckItem) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: item.status.icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(item.status.color)
                    .frame(width: 22)

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.white)
                    if !item.detail.isEmpty {
                        Text(item.detail)
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundColor(Color.white.opacity(0.68))
                            .lineLimit(2)
                    }
                }

                Spacer(minLength: 8)

                if item.status != .pass, let action = item.fixAction {
                    Button(action.buttonTitle) {
                        state.executeFix(action)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .tint(item.status == .fail ? Color(red: 0.85, green: 0.28, blue: 0.28) : Color(red: 0.82, green: 0.56, blue: 0.12))
                    .disabled(state.isApplying)
                } else {
                    Text(item.status.label)
                        .font(.system(size: 11, weight: .bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(item.status.color.opacity(0.16))
                        .foregroundColor(item.status.color)
                        .clipShape(Capsule())
                }
            }

            // Show clear Chinese guidance automatically whenever item is FAIL or WARN!
            if item.status == .fail || item.status == .warn {
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "lightbulb.fill")
                        .font(.system(size: 11))
                        .foregroundColor(item.status.color)
                        .padding(.top, 2)
                    Text(item.guidance)
                        .font(.system(size: 11.5))
                        .foregroundColor(Color.white.opacity(0.84))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(item.status.color.opacity(0.10))
                .cornerRadius(8)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(cardBg)
        .overlay(
            RoundedRectangle(cornerRadius: 11)
                .stroke(item.status == .fail ? CheckStatus.fail.color.opacity(0.45) :
                        (item.status == .warn ? CheckStatus.warn.color.opacity(0.35) : borderSubtle),
                        lineWidth: 1)
        )
        .cornerRadius(11)
    }

    // MARK: - Bottom Status Banner
    private var bottomStatusBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: state.bannerIsError ? "exclamationmark.circle.fill" : "checkmark.circle.fill")
                .foregroundColor(state.bannerIsError ? CheckStatus.fail.color : CheckStatus.pass.color)
            Text(state.statusBanner)
                .font(.system(size: 12))
                .foregroundColor(.white.opacity(0.88))
                .lineLimit(1)
            Spacer()
            Text("v1.0 · by @hey_matcha404")
                .font(.system(size: 11, design: .monospaced))
                .foregroundColor(.secondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Color(red: 0.055, green: 0.082, blue: 0.149))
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

import SwiftUI
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // Keep running quietly in macOS Menu Bar so alert shield stays active
        return false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            NSApp.activate(ignoringOtherApps: true)
            for window in NSApp.windows where window.canBecomeMain {
                window.makeKeyAndOrderFront(nil)
            }
        }
        return true
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        UserDefaults.standard.set(false, forKey: "NSQuitAlwaysKeepsWindows")
        DispatchQueue.main.async {
            for window in NSApp.windows where window.canBecomeMain {
                window.isRestorable = false
                window.titlebarAppearsTransparent = true
                window.titleVisibility = .hidden
                window.isMovableByWindowBackground = true
                window.backgroundColor = .clear
                window.center()
            }
        }
    }
}

@main
struct AIHydraGuardApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var state = AppState()

    init() {
        NSApplication.shared.setActivationPolicy(.regular)
    }

    var body: some Scene {
        WindowGroup("AI Hydra Guard · AI 九头蛇守卫", id: "main") {
            ContentView(state: state)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1240, height: 805)

        // Lightweight macOS Menu Bar Status Shield (alerts immediately on Clash drop / mode drift / KYC active)
        MenuBarExtra {
            MenuBarDropdownView(state: state)
        } label: {
            menuBarIcon
        }
    }

    private var menuBarIcon: some View {
        let iconName: String
        switch state.menuBarSeverity {
        case .healthy: iconName = "shield.checkered"
        case .warning: iconName = "exclamationmark.shield.fill"
        case .alert:   iconName = "xmark.shield.fill"
        }
        return Image(systemName: iconName)
    }
}

struct MenuBarDropdownView: View {
    @ObservedObject var state: AppState
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Text(state.menuBarStatusLine)
            .font(.system(size: 12, weight: .semibold))

        if let snap = state.vpnSnapshot {
            Text("当前 VPN：\(snap.nodeName)（\(snap.report.grade)级 · \(snap.report.purityScore)分）")
        }

        Divider()

        Button("打开 AI Hydra Guard 主窗口") {
            NSApp.activate(ignoringOtherApps: true)
            if let win = NSApp.windows.first(where: { $0.canBecomeMain && $0.level == .normal }) {
                win.makeKeyAndOrderFront(nil)
            } else {
                openWindow(id: "main")
            }
        }

        Button("立即重新体检") {
            state.runFullScan()
            state.refreshRuleSetStatus()
            state.refreshVPNNodePurity()
            state.refreshRoutingDashboard()
            if !state.config.server.isEmpty { state.refreshIPPurity() }
        }
        .disabled(state.isScanning || state.isApplying)

        if !state.backups.isEmpty {
            Button("↩ 恢复上次配置备份…") {
                state.requestRestoreBackupWithConfirmation()
            }
            .disabled(state.isApplying || state.isScanning)
        }

        Divider()

        Button(state.kycShareActive ? "🟡 关闭手机临时 KYC 共享并还原" : "📱 临时开启手机同 IP 过 KYC") {
            state.toggleTemporaryKYCShare(enable: !state.kycShareActive)
        }
        .disabled(state.isTogglingKYC)

        if let upd = state.availableUpdate {
            Button("🎉 下载新版本 \(upd.latestVersion) ↗") {
                state.openURL("https://ai-hydra-guard.pages.dev/")
            }
        } else {
            Button(state.isCheckingUpdate ? "正在检查更新..." : "检查新版本 (v\(SystemEngine.appVersion))") {
                state.checkForUpdates(userInitiated: true)
            }
            .disabled(state.isCheckingUpdate)
        }

        Divider()

        Button("退出 AI Hydra Guard") {
            NSApp.terminate(nil)
        }
        .keyboardShortcut("q")
    }
}

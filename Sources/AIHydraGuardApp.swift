import SwiftUI
import AppKit

@main
struct AIHydraGuardApp: App {
    init() {
        NSApplication.shared.setActivationPolicy(.regular)
    }

    var body: some Scene {
        WindowGroup("AI Hydra Guard · AI 九头蛇守卫") {
            ContentView()
        }
        .windowStyle(.titleBar)
        .defaultSize(width: 1120, height: 780)
    }
}

import AppKit
import Darwin
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        if CommandLine.arguments.contains("--self-test") {
            Task {
                let result = await SelfTestRunner.run()
                fflush(stdout)
                fflush(stderr)
                exit(result)
            }
            return
        }
        if CommandLine.arguments.contains("--show-window") {
            NSApp.setActivationPolicy(.regular)
            revealFirstWindow(attemptsRemaining: 20)
            return
        }
        NSApp.setActivationPolicy(.accessory)
    }

    private func revealFirstWindow(attemptsRemaining: Int) {
        if let window = NSApp.windows.first(where: { $0.canBecomeKey }) {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        } else if attemptsRemaining > 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
                self?.revealFirstWindow(attemptsRemaining: attemptsRemaining - 1)
            }
        }
    }
}

@main
struct OCXBarApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var store = AppStore()

    var body: some Scene {
        Window("OCX Bar", id: "main") {
            ContentView(store: store)
                .frame(minWidth: 880, minHeight: 580)
        }
        .defaultSize(width: 1040, height: 700)

        MenuBarExtra {
            MenuBarView(store: store)
        } label: {
            Label("OCX Bar", systemImage: store.runtimeState.symbol)
        }
        .menuBarExtraStyle(.window)
    }
}

//
//  AppDeployX.swift
//  AppDeployX
//
//  Created by Daniel Hsieh on 2025/11/19.
//

import SwiftUI

@main
struct AppDeployX: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var appState = AppState()
    private let appUpdater = AppUpdater()
    
    var body: some Scene {
        Window("AppDeployX", id: "main") {
            ContentView()
                .environmentObject(appState)
                .frame(minWidth: 900, minHeight: 600)
        }
        .commands {
            // Single-window app: no File > New Window
            CommandGroup(replacing: .newItem) {}
            CommandGroup(after: .appInfo) {
                CheckForUpdatesView(updater: appUpdater.updater)
            }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

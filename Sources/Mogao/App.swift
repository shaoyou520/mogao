import SwiftUI
import AppKit

@main
struct MogaoApp: App {
    @StateObject private var store = Store()
    @StateObject private var aiStore = AIConfigStore()
    @AppStorage("focusMode") private var focusMode = false
    @AppStorage("appearance") private var appearance = 0
    @AppStorage("showLibrary") private var showLibrary = true

    var body: some Scene {
        WindowGroup {
            Group {
                if showLibrary {
                    LibraryView()
                } else {
                    ContentView()
                }
            }
            .environmentObject(store)
            .environmentObject(aiStore)
            .frame(minWidth: 900, minHeight: 600)
            .onAppear {
                applyAppearance(appearance)
            }
            .onChange(of: appearance) { _, newValue in
                applyAppearance(newValue)
            }
        }
        .windowToolbarStyle(.unified)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("新建小说") {
                    NotificationCenter.default.post(name: .newNovel, object: nil)
                }
                .keyboardShortcut("n", modifiers: .command)
            }
            CommandMenu("写作") {
                Button("返回书架") {
                    showLibrary = true
                }
                .keyboardShortcut("l", modifiers: [.command, .shift])
                Button("导入小说…") {
                    NotificationCenter.default.post(name: .importNovel, object: nil)
                }
                .keyboardShortcut("i", modifiers: [.command, .shift])
                Divider()
                Button("切换专注模式") {
                    focusMode.toggle()
                }
                .keyboardShortcut("f", modifiers: [.command, .shift])
                Button("保存") {
                    store.saveNow()
                }
                .keyboardShortcut("s", modifiers: .command)
            }
        }

        Settings {
            SettingsView()
                .environmentObject(store)
                .environmentObject(aiStore)
        }
    }

    private func applyAppearance(_ value: Int) {
        DispatchQueue.main.async {
            switch value {
            case 1: NSApp.appearance = NSAppearance(named: .aqua)
            case 2: NSApp.appearance = NSAppearance(named: .darkAqua)
            default: NSApp.appearance = nil
            }
        }
    }
}

extension Notification.Name {
    static let newNovel = Notification.Name("newNovel")
    static let exportNovel = Notification.Name("exportNovel")
    static let importNovel = Notification.Name("importNovel")
}

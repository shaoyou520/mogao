import SwiftUI

struct SettingsView: View {
    @AppStorage("appearance") private var appearance = 0
    @AppStorage("editorFontSize") private var fontSize: Double = 18
    @AppStorage("focusMode") private var focusMode = false

    var body: some View {
        TabView {
            generalSettings
                .tabItem { Label("通用", systemImage: "gearshape") }
            AISettingsView()
                .tabItem { Label("AI 助手", systemImage: "sparkles") }
        }
        .frame(width: 560, height: 640)
    }

    private var generalSettings: some View {
        Form {
            Section("外观") {
                Picker("主题", selection: $appearance) {
                    Text("跟随系统").tag(0)
                    Text("浅色").tag(1)
                    Text("深色").tag(2)
                }
                .pickerStyle(.segmented)
            }

            Section("编辑器") {
                HStack {
                    Text("正文字号")
                    Slider(value: $fontSize, in: 14...28, step: 1)
                    Text("\(Int(fontSize)) pt").monospacedDigit().frame(width: 50)
                }
                Toggle("默认开启专注模式", isOn: $focusMode)
            }

            Section("关于") {
                HStack {
                    Text("墨稿 · 本地小说写作工具")
                    Spacer()
                    Text("v1.1").foregroundColor(.secondary)
                }
                Text("小说数据仅保存在本机。AI 功能使用你自配置的服务端点。")
                    .font(.caption).foregroundColor(.secondary)
            }
        }
        .padding(20)
    }
}

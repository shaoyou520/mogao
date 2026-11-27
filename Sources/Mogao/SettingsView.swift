import SwiftUI

struct SettingsView: View {
    @AppStorage("appearance") private var appearance = 0
    @AppStorage("editorFontSize") private var fontSize: Double = 18
    @AppStorage("focusMode") private var focusMode = false
    @AppStorage("paperTheme") private var paperTheme = 0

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
            Section("外观主题") {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 12)], spacing: 14) {
                    ForEach(AppTheme.allCases) { theme in
                        Button {
                            appearance = theme.rawValue
                        } label: {
                            VStack(spacing: 6) {
                                ZStack {
                                    LinearGradient(colors: theme.swatches, startPoint: .topLeading, endPoint: .bottomTrailing)
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                    if appearance == theme.rawValue {
                                        RoundedRectangle(cornerRadius: 8)
                                            .stroke(Color.accentColor, lineWidth: 2.5)
                                    }
                                    if appearance == theme.rawValue {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundColor(.white).font(.caption)
                                            .shadow(radius: 2)
                                    }
                                }
                                .frame(height: 46)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8).stroke(Color.secondary.opacity(0.2), lineWidth: 0.5)
                                )
                                Text(theme.name)
                                    .font(.caption)
                                    .foregroundColor(appearance == theme.rawValue ? .accentColor : .primary)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 6)
            }

            Section("稿纸背景") {
                Picker("背景", selection: $paperTheme) {
                    ForEach(PaperTheme.allCases) { paper in
                        Text(paper.name).tag(paper.rawValue)
                    }
                }
                .pickerStyle(.segmented)
                HStack(spacing: 16) {
                    ForEach(PaperTheme.allCases) { paper in
                        VStack(spacing: 4) {
                            RoundedRectangle(cornerRadius: 5)
                                .fill(paper.color(isDark: isDarkAppearance(appearance)))
                                .frame(width: 44, height: 30)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 5)
                                        .stroke(paperTheme == paper.rawValue ? Color.accentColor : Color.secondary.opacity(0.3),
                                                lineWidth: paperTheme == paper.rawValue ? 2 : 0.5)
                                )
                            Text(paper.name).font(.caption2).foregroundColor(.secondary)
                        }
                    }
                }
                .padding(.vertical, 4)
                Text("稿纸背景仅作用于写作编辑区。").font(.caption2).foregroundColor(.secondary)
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

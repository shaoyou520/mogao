import SwiftUI

struct AISettingsView: View {
    @EnvironmentObject var aiStore: AIConfigStore
    @State private var testState: TestState = .idle
    @State private var editingTemplateID: UUID?
    @State private var selectedPresetID: UUID? = ServicePreset.all.first?.id

    enum TestState {
        case idle, testing, success(String), failure(String)

        var isTesting: Bool {
            if case .testing = self { return true }
            return false
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // 服务配置
                GroupBox(label: Label("服务配置", systemImage: "network")) {
                    VStack(alignment: .leading, spacing: 12) {
                        // 服务商预设
                        HStack {
                            Text("服务商").frame(width: 84, alignment: .leading)
                            Picker("", selection: $selectedPresetID) {
                                Text("自定义").tag(UUID?.none)
                                ForEach(ServicePreset.all) { preset in
                                    Text(preset.name).tag(Optional(preset.id))
                                }
                            }
                            .pickerStyle(.menu)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .onChange(of: selectedPresetID) { _, newID in
                                if let preset = ServicePreset.all.first(where: { $0.id == newID }) {
                                    aiStore.config.baseURL = preset.baseURL
                                    aiStore.config.model = preset.model
                                }
                            }
                        }
                        if let preset = ServicePreset.all.first(where: { $0.id == selectedPresetID }) {
                            Text(preset.note).font(.caption).foregroundColor(.secondary)
                                .padding(.leading, 84)
                        }

                        labeledField("Base URL", text: $aiStore.config.baseURL,
                                     placeholder: "https://api.openai.com/v1")
                        Text("兼容 OpenAI 格式的服务端地址，末尾不要带 /chat/completions；可填任意自建服务。")
                            .font(.caption).foregroundColor(.secondary)

                        labeledField("API Key", text: $aiStore.config.apiKey,
                                     placeholder: "本地服务可留空", secure: true)

                        labeledField("模型名称", text: $aiStore.config.model,
                                     placeholder: "gpt-4o-mini")

                        HStack {
                            Text("创造性").frame(width: 84, alignment: .leading)
                            Slider(value: $aiStore.config.temperature, in: 0...2, step: 0.1)
                            Text(String(format: "%.1f", aiStore.config.temperature))
                                .monospacedDigit().frame(width: 36)
                        }

                        HStack {
                            Text("超时").frame(width: 84, alignment: .leading)
                            Slider(value: $aiStore.config.timeout, in: 10...180, step: 10)
                            Text("\(Int(aiStore.config.timeout))s").monospacedDigit().frame(width: 36)
                        }

                        HStack {
                            Toggle("发送整章作为上下文", isOn: $aiStore.config.sendFullContext)
                            Spacer()
                            testButton
                        }
                        testResult
                    }
                    .padding(12)
                }

                // 提示词模板
                GroupBox(label: Label("提示词模板", systemImage: "text.badge.star")) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("每个功能都有独立模板，点击展开编辑。支持占位符：{书名} {章节} {正文} {类型} {简介}")
                            .font(.caption).foregroundColor(.secondary)

                        ForEach($aiStore.templates) { $template in
                            TemplateEditor(template: $template,
                                           isExpanded: Binding(
                                            get: { editingTemplateID == template.id },
                                            set: { expanded in
                                                if expanded {
                                                    editingTemplateID = template.id
                                                } else if editingTemplateID == template.id {
                                                    editingTemplateID = nil
                                                }
                                            }
                                           ),
                                           onDelete: {
                                                if !template.isBuiltIn {
                                                    aiStore.templates.removeAll { $0.id == template.id }
                                                }
                                           })
                        }

                        HStack {
                            Button {
                                aiStore.templates.append(PromptTemplate(
                                    name: "自定义功能", icon: "sparkles",
                                    systemPrompt: "你是一位专业的写作助手。",
                                    userPrompt: "小说《{书名}》：\n{正文}"
                                ))
                            } label: {
                                Label("新建模板", systemImage: "plus")
                            }
                            Spacer()
                            Button("恢复内置模板") { aiStore.resetTemplates() }
                        }
                    }
                    .padding(12)
                }

                Text("提示：API Key 仅保存在本机 ~/Library/Application Support/墨稿/ai_config.json。使用 AI 功能时，所选文字会发送到你配置的服务端。")
                    .font(.caption).foregroundColor(.secondary)
            }
            .padding(20)
        }
        .frame(width: 560, height: 640)
        .onAppear {
            let current = aiStore.config.trimmedBaseURL
            selectedPresetID = ServicePreset.all.first(where: {
                $0.baseURL.trimmingCharacters(in: CharacterSet(charactersIn: "/")) == current
            })?.id
        }
    }

    private func labeledField(_ label: String, text: Binding<String>, placeholder: String, secure: Bool = false) -> some View {
        HStack {
            Text(label).frame(width: 84, alignment: .leading)
            Group {
                if secure {
                    SecureField(placeholder, text: text)
                } else {
                    TextField(placeholder, text: text)
                }
            }
            .textFieldStyle(.roundedBorder)
        }
    }

    private var testButton: some View {
        Button {
            Task {
                testState = .testing
                do {
                    let reply = try await AIService.testConnection(config: aiStore.config)
                    testState = .success(reply)
                } catch {
                    testState = .failure(error.localizedDescription)
                }
            }
        } label: {
            if case .testing = testState {
                ProgressView().controlSize(.small)
            } else {
                Label("测试连接", systemImage: "bolt")
            }
        }
        .disabled(testState.isTesting || !aiStore.config.isConfigured)
    }

    @ViewBuilder
    private var testResult: some View {
        switch testState {
        case .success(let reply):
            HStack {
                Image(systemName: "checkmark.circle.fill").foregroundColor(.green)
                Text("连接成功，模型回复：\(reply)").font(.caption).foregroundColor(.secondary)
                Spacer()
            }
        case .failure(let msg):
            HStack(alignment: .top) {
                Image(systemName: "xmark.circle.fill").foregroundColor(.red)
                Text(msg).font(.caption).foregroundColor(.red).fixedSize(horizontal: false, vertical: true)
                Spacer()
            }
        default:
            EmptyView()
        }
    }
}

// MARK: - 单个模板编辑器

struct TemplateEditor: View {
    @Binding var template: PromptTemplate
    @Binding var isExpanded: Bool
    let onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: template.icon).foregroundColor(.accentColor).frame(width: 20)
                TextField("功能名称", text: $template.name)
                    .textFieldStyle(.plain).font(.system(size: 13, weight: .semibold))
                if !template.isBuiltIn {
                    Button(role: .destructive, action: onDelete) {
                        Image(systemName: "trash").font(.caption)
                    }.buttonStyle(.plain)
                }
                Spacer()
                Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .contentShape(Rectangle())
            .onTapGesture { withAnimation { isExpanded.toggle() } }

            if isExpanded {
                VStack(alignment: .leading, spacing: 6) {
                    Text("System 提示词").font(.caption).foregroundColor(.secondary)
                    TextEditor(text: $template.systemPrompt)
                        .font(.system(size: 12, design: .monospaced))
                        .frame(height: 90)
                        .padding(4)
                        .background(RoundedRectangle(cornerRadius: 5).fill(Color(nsColor: .controlBackgroundColor)))

                    Text("User 提示词模板").font(.caption).foregroundColor(.secondary)
                    TextEditor(text: $template.userPrompt)
                        .font(.system(size: 12, design: .monospaced))
                        .frame(height: 100)
                        .padding(4)
                        .background(RoundedRectangle(cornerRadius: 5).fill(Color(nsColor: .controlBackgroundColor)))

                    Toggle("需要选中文字", isOn: $template.needsSelection).font(.caption)
                }
                .padding(.leading, 28)
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color(nsColor: .controlBackgroundColor).opacity(0.5)))
    }
}

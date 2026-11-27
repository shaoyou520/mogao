import SwiftUI
import AppKit

/// AI 写作助手面板
struct AIAssistantPanel: View {
    @EnvironmentObject var aiStore: AIConfigStore
    let novel: Novel
    let chapter: Chapter
    /// 打开时自动捕获的选中文字
    let initialSelection: String?
    /// 把结果应用到编辑器
    let onApply: (String, ApplyMode) -> Void
    let onClose: () -> Void

    enum ApplyMode { case replaceSelection, insert, replaceChapter }

    @State private var selectedTemplateID: UUID?
    @State private var inputText: String = ""
    @State private var result: String = ""
    @State private var isGenerating = false
    @State private var errorMessage: String?
    @State private var showFullscreenResult = false

    private var currentTemplate: PromptTemplate? {
        aiStore.templates.first { $0.id == selectedTemplateID } ?? aiStore.templates.first
    }

    private var context: PromptContext {
        PromptContext(
            bookTitle: novel.title,
            chapterTitle: chapter.title,
            body: inputText.isEmpty ? (aiStore.config.sendFullContext ? chapter.content : "") : inputText,
            genre: novel.genre,
            synopsis: novel.synopsis
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // 标题
            HStack {
                Label("AI 写作助手", systemImage: "sparkles")
                    .font(.headline)
                Spacer()
                Button { onClose() } label: { Image(systemName: "xmark.circle.fill") }
                    .buttonStyle(.plain).foregroundColor(.secondary)
            }

            if !aiStore.config.isConfigured {
                VStack(spacing: 12) {
                    Image(systemName: "gearshape.2").font(.system(size: 32)).foregroundColor(.secondary)
                    Text("尚未配置 AI 服务").font(.headline)
                    Text("请打开 设置 → AI 助手，填写服务地址和模型。")
                        .font(.caption).foregroundColor(.secondary).multilineTextAlignment(.center)
                    Button("打开设置") {
                        NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 200)
            } else {
                // 功能选择
                Text("选择功能").font(.caption).foregroundColor(.secondary)
                Picker("", selection: $selectedTemplateID) {
                    ForEach(aiStore.templates) { t in
                        Text(t.name).tag(Optional(t.id))
                    }
                }
                .pickerStyle(.menu)
                .frame(maxWidth: .infinity)
                .onAppear { selectedTemplateID = aiStore.templates.first?.id }

                // 输入文字
                HStack {
                    Text(currentTemplate?.needsSelection == true ? "选中文字 / 输入内容" : "补充内容（可选）")
                        .font(.caption).foregroundColor(.secondary)
                    Spacer()
                    if let sel = initialSelection, !sel.isEmpty {
                        Button("使用选中文字") { inputText = sel }.font(.caption)
                    }
                    Button("清空") { inputText = "" }.font(.caption)
                }
                TextEditor(text: $inputText)
                    .font(.system(size: 13))
                    .frame(height: 90)
                    .padding(4)
                    .background(RoundedRectangle(cornerRadius: 6).fill(Color(nsColor: .controlBackgroundColor)))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.gray.opacity(0.2), lineWidth: 0.5))

                // 生成按钮
                HStack {
                    if let err = errorMessage {
                        Text(err).font(.caption).foregroundColor(.red).lineLimit(2)
                    }
                    Spacer()
                    Button {
                        generate()
                    } label: {
                        if isGenerating {
                            ProgressView().controlSize(.small)
                        } else {
                            Label("生成", systemImage: "sparkles")
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isGenerating)
                }

                // 结果
                if !result.isEmpty {
                    Divider()
                    HStack {
                        Text("生成结果").font(.caption).foregroundColor(.secondary)
                        Spacer()
                        Button("复制") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(result, forType: .string)
                        }.font(.caption)
                        Button {
                            showFullscreenResult = true
                        } label: {
                            Label("全屏查看", systemImage: "arrow.up.left.and.arrow.down.right")
                                .font(.caption)
                        }
                        .help("在独立大窗口中查看和编辑生成结果")
                    }
                    TextEditor(text: $result)
                        .font(.system(size: 13))
                        .frame(minHeight: 120, maxHeight: 220)
                        .padding(4)
                        .background(RoundedRectangle(cornerRadius: 6).fill(Color(nsColor: .controlBackgroundColor)))

                    HStack {
                        Button("替换选中") { onApply(result, .replaceSelection); onClose() }
                        Button("插入到光标") { onApply(result, .insert); onClose() }
                        Button("替换整章") { onApply(result, .replaceChapter); onClose() }
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
        .padding(16)
        .frame(width: 440)
        .sheet(isPresented: $showFullscreenResult) {
            FullscreenResultView(
                result: $result,
                onApply: { mode in onApply(result, mode); onClose() }
            )
        }
    }

    private func generate() {
        guard let template = currentTemplate else { return }

        isGenerating = true
        errorMessage = nil
        result = ""

        let system = template.resolvedSystem(context: context)
        let user = template.resolvedUser(context: context)
        let config = aiStore.config

        Task { @MainActor in
            defer { isGenerating = false }
            do {
                // 流式逐字输出：每收到一段就追加到结果区
                _ = try await AIService.streamComplete(
                    config: config,
                    systemPrompt: system,
                    userPrompt: user
                ) { chunk in
                    result += chunk
                }
                result = result.trimmingCharacters(in: .whitespacesAndNewlines)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

/// 全屏结果查看/编辑窗口
private struct FullscreenResultView: View {
    @Binding var result: String
    let onApply: (AIAssistantPanel.ApplyMode) -> Void
    @Environment(\.dismiss) private var dismiss

    private var charCount: Int { result.count }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("生成结果", systemImage: "sparkles")
                    .font(.headline)
                Text("\(charCount) 字").font(.caption).foregroundColor(.secondary)
                Spacer()
                Button("复制") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(result, forType: .string)
                }
                Button { dismiss() } label: {
                    Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                .help("关闭（Esc）")
            }

            TextEditor(text: $result)
                .font(.system(size: 17, design: .serif))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(8)
                .background(RoundedRectangle(cornerRadius: 8).fill(Color(nsColor: .textBackgroundColor)))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.gray.opacity(0.2), lineWidth: 0.5))

            HStack {
                Text("可直接编辑上方文本，再应用到正文").font(.caption).foregroundColor(.secondary)
                Spacer()
                Button("替换选中") { onApply(.replaceSelection) }
                Button("插入到光标") { onApply(.insert) }
                Button("替换整章") { onApply(.replaceChapter) }
            }
            .buttonStyle(.bordered)
        }
        .padding(20)
        .frame(minWidth: 820, idealWidth: 1280, maxWidth: .infinity,
               minHeight: 600, idealHeight: 860, maxHeight: .infinity)
        .onExitCommand { dismiss() }
    }
}

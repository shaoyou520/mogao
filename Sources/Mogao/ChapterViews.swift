import SwiftUI

// MARK: - 章节列表（侧边栏，按卷分组）

struct ChapterListView: View {
    @Binding var novel: Novel
    @Binding var selectedChapterID: UUID?
    // 折叠状态持久化：按卷 ID（未分卷用固定 key）记录
    @AppStorage("collapsedVolumeIDs") private var collapsedIDsCSV = ""

    // 标题编辑：默认显示文字，双击才进入编辑（Finder 风格）
    @State private var editingVolumeID: UUID?
    @State private var editingChapterID: UUID?
    @FocusState private var titleFieldFocused: Bool
    @State private var pendingVolumeToggle: DispatchWorkItem?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("目录").font(.caption).foregroundColor(.secondary).textCase(.uppercase)
                Spacer()
                Menu {
                    Button { addVolume() } label: { Label("新建卷", systemImage: "folder.badge.plus") }
                    Button { addChapter(to: novel.volumes.first?.id) } label: { Label("添加章节", systemImage: "doc.badge.plus") }
                } label: {
                    Image(systemName: "plus.circle")
                }
                .buttonStyle(.plain).help("新建卷 / 添加章节")
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 6)

            List {
                ForEach(novel.volumes) { volume in
                    Section(header: volumeHeader(volume)) {
                        if !isCollapsed(volume.id) {
                            ForEach(chapterIndices(in: volume.id), id: \.self) { idx in
                                chapterRow(index: idx)
                            }
                            Button { addChapter(to: volume.id) } label: {
                                HStack {
                                    Image(systemName: "plus").font(.caption)
                                    Text("添加章节").font(.caption)
                                }.foregroundColor(.secondary)
                            }
                            .buttonStyle(.plain)
                            .padding(.leading, 24)
                        }
                    }
                }

                if hasUnassigned {
                    Section(header: unassignedHeader) {
                        if !isCollapsed(nil) {
                            ForEach(chapterIndices(in: nil), id: \.self) { idx in
                                chapterRow(index: idx)
                            }
                        }
                    }
                }
            }
            .listStyle(.sidebar)
        }
        // 输入框失焦（点击别处 / 切换窗口）时自动结束编辑
        .onChange(of: titleFieldFocused) { _, focused in
            if !focused { editingVolumeID = nil; editingChapterID = nil }
        }
    }

    private func volumeHeader(_ volume: Volume) -> some View {
        HStack(spacing: 6) {
            collapseButton(for: volume.id)
            if editingVolumeID == volume.id {
                TextField("卷标题", text: volumeBinding(volume).title)
                    .font(.system(size: 12, weight: .semibold))
                    .textFieldStyle(.plain)
                    .focused($titleFieldFocused)
                    .onAppear { titleFieldFocused = true }
                    .onSubmit { endTitleEditing() }
                    .onExitCommand { endTitleEditing() }
            } else {
                Text(volume.title.isEmpty ? "未命名卷" : volume.title)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
                    .onTapGesture(count: 2) { startEditingVolume(volume.id) }
            }
            Spacer()
            Text("\(novel.chapters(in: volume.id).count)章")
                .font(.caption2).foregroundColor(.secondary)
            Menu {
                Button { addChapter(to: volume.id) } label: { Label("在此卷添加章节", systemImage: "doc.badge.plus") }
                Button { startEditingVolume(volume.id) } label: { Label("重命名卷", systemImage: "pencil") }
                Divider()
                Button(role: .destructive) { deleteVolume(volume) } label: { Label("删除卷", systemImage: "trash") }
            } label: {
                Image(systemName: "ellipsis").font(.caption)
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
        .onTapGesture { scheduleVolumeToggle(volume.id) }
    }

    /// 单击折叠延迟执行，双击重命名时取消，避免双击误折叠
    private func scheduleVolumeToggle(_ id: UUID) {
        pendingVolumeToggle?.cancel()
        let work = DispatchWorkItem {
            if self.editingVolumeID != id { self.toggleCollapse(id) }
        }
        pendingVolumeToggle = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: work)
    }

    private var unassignedHeader: some View {
        HStack(spacing: 6) {
            collapseButton(for: nil)
            Text("未分卷").font(.caption).foregroundColor(.secondary)
        }
        .contentShape(Rectangle())
        .onTapGesture { toggleCollapse(nil) }
    }

    /// 双击卷标题进入重命名（取消可能挂起的单击折叠）
    private func startEditingVolume(_ id: UUID) {
        pendingVolumeToggle?.cancel()
        pendingVolumeToggle = nil
        editingChapterID = nil
        editingVolumeID = id
    }

    /// 双击章节标题进入重命名
    private func startEditingChapter(_ id: UUID) {
        editingVolumeID = nil
        editingChapterID = id
    }

    /// 结束标题编辑：回车 / Esc 都会收起输入框并释放焦点
    private func endTitleEditing() {
        editingVolumeID = nil
        editingChapterID = nil
        titleFieldFocused = false
    }

    /// 折叠/展开按钮：点击箭头即可切换，箭头方向随之变化
    private func collapseButton(for volumeID: UUID?) -> some View {
        Button { toggleCollapse(volumeID) } label: {
            Image(systemName: "chevron.down")
                .font(.caption2)
                .foregroundColor(.secondary)
                .rotationEffect(.degrees(isCollapsed(volumeID) ? -90 : 0))
                .animation(.easeInOut(duration: 0.15), value: isCollapsed(volumeID))
                .frame(width: 18, height: 18)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(isCollapsed(volumeID) ? "展开此卷" : "折叠此卷")
    }

    private var currentCollapsedIDs: [String] {
        collapsedIDsCSV.isEmpty ? [] : collapsedIDsCSV.split(separator: ",").map(String.init)
    }

    private func isCollapsed(_ volumeID: UUID?) -> Bool {
        currentCollapsedIDs.contains(collapseKey(volumeID))
    }

    private func toggleCollapse(_ volumeID: UUID?) {
        let key = collapseKey(volumeID)
        var ids = currentCollapsedIDs
        if let index = ids.firstIndex(of: key) {
            ids.remove(at: index)
        } else {
            ids.append(key)
        }
        collapsedIDsCSV = ids.joined(separator: ",")
    }

    private func collapseKey(_ volumeID: UUID?) -> String {
        volumeID?.uuidString ?? "__unassigned__"
    }

    private func chapterRow(index: Int) -> some View {
        let chapter = novel.chapters[index]
        return HStack(spacing: 8) {
            Circle().fill(statusColor(chapter.status)).frame(width: 7, height: 7)
            VStack(alignment: .leading, spacing: 2) {
                if editingChapterID == chapter.id {
                    TextField("章节标题", text: Binding(
                        get: { novel.chapters[index].title },
                        set: { novel.chapters[index].title = $0 }
                    ))
                    .font(.system(size: 13, weight: .medium))
                    .textFieldStyle(.plain)
                    .focused($titleFieldFocused)
                    .onAppear { titleFieldFocused = true }
                    .onSubmit { endTitleEditing() }
                    .onExitCommand { endTitleEditing() }
                } else {
                    Text(chapter.title.isEmpty ? "新章节" : chapter.title)
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                        .onTapGesture(count: 2) { startEditingChapter(chapter.id) }
                }
                Text("\(chapter.wordCount) 字").font(.caption2).foregroundColor(.secondary)
            }
            Spacer()
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 8)
        .background(RoundedRectangle(cornerRadius: 6)
            .fill(chapter.id == selectedChapterID ? Color.accentColor.opacity(0.15) : Color.clear))
        .contentShape(Rectangle())
        .onTapGesture {
            if editingChapterID != chapter.id { selectedChapterID = chapter.id }
        }
        .contextMenu {
            Picker("状态", selection: Binding(
                get: { novel.chapters[index].status },
                set: { novel.chapters[index].status = $0 }
            )) {
                ForEach(ChapterStatus.allCases) { s in
                    Label(s.rawValue, systemImage: s == .done ? "checkmark.circle" : "circle").tag(s)
                }
            }
            Button { startEditingChapter(chapter.id) } label: { Label("重命名", systemImage: "pencil") }
            Menu("移动到卷") {
                ForEach(novel.volumes) { v in
                    Button(v.title) { moveChapter(chapter.id, to: v.id) }
                }
            }
            Divider()
            Button(role: .destructive) { deleteChapter(chapter.id) } label: { Label("删除章节", systemImage: "trash") }
        }
    }

    private var hasUnassigned: Bool {
        novel.chapters.contains { c in
            c.volumeID == nil || !novel.volumes.contains { $0.id == c.volumeID }
        }
    }

    private func chapterIndices(in volumeID: UUID?) -> [Int] {
        novel.chapters.indices.filter { idx in
            if let vid = volumeID {
                return novel.chapters[idx].volumeID == vid
            } else {
                let cid = novel.chapters[idx].volumeID
                return cid == nil || !novel.volumes.contains { $0.id == cid }
            }
        }
    }

    private func volumeBinding(_ volume: Volume) -> Binding<Volume> {
        Binding(
            get: { novel.volumes.first { $0.id == volume.id } ?? volume },
            set: { new in
                if let i = novel.volumes.firstIndex(where: { $0.id == volume.id }) {
                    novel.volumes[i] = new
                }
            }
        )
    }

    private func addVolume() {
        let v = Volume(title: "第\(novel.volumes.count + 1)卷")
        novel.volumes.append(v)
    }

    private func addChapter(to volumeID: UUID?) {
        var ch = Chapter()
        ch.volumeID = volumeID ?? novel.volumes.first?.id
        if let vid = ch.volumeID {
            ch.title = "第\(novel.chapters(in: vid).count + 1)章"
        }
        novel.chapters.append(ch)
        selectedChapterID = ch.id
    }

    private func deleteVolume(_ volume: Volume) {
        novel.volumes.removeAll { $0.id == volume.id }
        for i in novel.chapters.indices where novel.chapters[i].volumeID == volume.id {
            novel.chapters[i].volumeID = nil
        }
    }

    private func moveChapter(_ id: UUID, to volumeID: UUID) {
        if let i = novel.chapters.firstIndex(where: { $0.id == id }) {
            novel.chapters[i].volumeID = volumeID
        }
    }

    private func deleteChapter(_ id: UUID) {
        novel.chapters.removeAll { $0.id == id }
        if selectedChapterID == id { selectedChapterID = novel.chapters.first?.id }
    }
}

// MARK: - 写作编辑器

struct WritingEditorView: View {
    @EnvironmentObject var aiStore: AIConfigStore
    @Binding var novel: Novel
    @Binding var selectedChapterID: UUID?
    @AppStorage("editorFontSize") private var fontSize = 18
    @AppStorage("focusMode") private var focusMode = false
    @AppStorage("paperTheme") private var paperTheme = 0
    @AppStorage("appearance") private var appearance = 0

    @State private var showAI = false
    @State private var aiSelection: (range: NSRange, text: String)? = nil

    private var chapterBinding: Binding<Chapter>? {
        guard let id = selectedChapterID,
              let idx = novel.chapters.firstIndex(where: { $0.id == id }) else { return nil }
        return Binding(
            get: { novel.chapters[idx] },
            set: { novel.chapters[idx] = $0 }
        )
    }

    var body: some View {
        Group {
            if let cb = chapterBinding {
                VStack(spacing: 0) {
                    // 章节标题 + 状态 + AI
                    HStack {
                        TextField("章节标题", text: cb.title)
                            .font(.system(size: 24, weight: .bold, design: .serif))
                            .textFieldStyle(.plain)
                        Spacer()
                        Picker("", selection: cb.status) {
                            ForEach(ChapterStatus.allCases) { s in
                                Text(s.rawValue).tag(s)
                            }
                        }
                        .pickerStyle(.menu)
                        .frame(width: 110)
                        Button {
                            aiSelection = TextSelection.currentSelection()
                            showAI = true
                        } label: {
                            Label("AI 助手", systemImage: "sparkles")
                        }
                        .help("选中文字后使用 AI 续写 / 润色 / 起名 / 大纲")
                    }
                    .padding(.horizontal, focusMode ? 60 : 32)
                    .padding(.top, 16)
                    .padding(.bottom, 8)

                    TextEditor(text: cb.content)
                        .font(.system(size: CGFloat(fontSize), design: .serif))
                        .lineSpacing(10)
                        .scrollContentBackground(.hidden)
                        .padding(.horizontal, focusMode ? 56 : 28)
                        .padding(.vertical, 8)

                    Divider()
                    HStack {
                        Label("本章 \(cb.wrappedValue.wordCount) 字", systemImage: "textformat.size")
                        Text("·").foregroundColor(.secondary)
                        Label("全书 \(novel.totalWords) 字", systemImage: "books.vertical")
                        Spacer()
                        if let updated = cb.wrappedValue.updatedAt as Date? {
                            Text("更新于 \(updated.chineseDateTime)")
                                .font(.caption).foregroundColor(.secondary)
                        }
                    }
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 8)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(PaperTheme(rawValue: paperTheme)?.color(isDark: isDarkAppearance(appearance)) ?? Color.white)
            } else {
                VStack(spacing: 12) {
                    Image(systemName: "doc.text").font(.system(size: 40)).foregroundColor(.secondary.opacity(0.5))
                    Text("从左侧选择一个章节，或新建一个章节开始写作")
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .sheet(isPresented: $showAI) {
            if let cb = chapterBinding {
                AIAssistantPanel(
                    novel: novel,
                    chapter: cb.wrappedValue,
                    initialSelection: aiSelection?.text,
                    onApply: { text, mode in applyAIResult(text, mode, chapterID: cb.wrappedValue.id) },
                    onClose: { showAI = false }
                )
                .environmentObject(aiStore)
            }
        }
        .onChange(of: chapterBinding?.wrappedValue.content) { _, _ in
            if let idx = novel.chapters.firstIndex(where: { $0.id == selectedChapterID }) {
                novel.chapters[idx].updatedAt = Date()
            }
        }
    }

    private func applyAIResult(_ text: String, _ mode: AIAssistantPanel.ApplyMode, chapterID: UUID) {
        guard let idx = novel.chapters.firstIndex(where: { $0.id == chapterID }) else { return }
        let original = novel.chapters[idx].content
        switch mode {
        case .replaceChapter:
            novel.chapters[idx].content = text
        case .replaceSelection:
            if let range = aiSelection {
                novel.chapters[idx].content = replaceUTF16(in: original, range: range.range, with: text)
            } else {
                novel.chapters[idx].content = original.isEmpty ? text : original + "\n\n" + text
            }
        case .insert:
            if let range = aiSelection {
                let insertRange = NSRange(location: range.range.location, length: 0)
                novel.chapters[idx].content = replaceUTF16(in: original, range: insertRange, with: text)
            } else {
                novel.chapters[idx].content = original.isEmpty ? text : original + "\n\n" + text
            }
        }
        novel.chapters[idx].updatedAt = Date()
    }
}

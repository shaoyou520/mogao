import SwiftUI

func statusColor(_ s: ChapterStatus) -> Color {
    switch s {
    case .outline: return .gray
    case .writing: return .orange
    case .done: return .green
    }
}

// MARK: - 工作区模块（VSCode 活动栏图标）

enum WorkspaceMode: String, CaseIterable, Identifiable {
    case writing = "写作"
    case mindmap = "脑图"
    case characters = "人物"
    case world = "设定"
    case synopsis = "简介"

    var id: String { rawValue }
    var title: String { rawValue }

    var icon: String {
        switch self {
        case .writing: return "square.and.pencil"
        case .mindmap: return "network"
        case .characters: return "person.2"
        case .world: return "globe"
        case .synopsis: return "doc.text"
        }
    }
}

struct ContentView: View {
    @EnvironmentObject private var store: Store
    @AppStorage("showLibrary") private var showLibrary = false
    @AppStorage("focusMode") private var focusMode = false
    @AppStorage("chapterListWidth") private var chapterListWidth: Double = 260
    @AppStorage("chapterListVisible") private var chapterListVisible = true
    @AppStorage("workspaceMode") private var workspaceModeRaw: String = WorkspaceMode.writing.rawValue
    @State private var selectedNovelID: UUID?
    @State private var selectedChapterID: UUID?
    @State private var showNewNovel = false
    @State private var panelDragBase: Double = 0

    private var currentMode: WorkspaceMode {
        WorkspaceMode(rawValue: workspaceModeRaw) ?? .writing
    }

    private var currentNovel: Novel? {
        store.library.novels.first { $0.id == selectedNovelID }
    }

    var body: some View {
        VStack(spacing: 0) {
            if let novel = currentNovel {
                detailHeader(novel: novelBinding(novel))
                Divider()
            }

            HStack(spacing: 0) {
                if !focusMode {
                    activityBar
                }
                workspace
            }
        }
        .themeSurface()
        .onAppear(perform: restoreSelection)
        .onChange(of: selectedNovelID) { _, _ in persistSelection() }
        .onChange(of: selectedChapterID) { _, _ in persistSelection() }
        .sheet(isPresented: $showNewNovel) {
            NewNovelSheet { novel in
                selectedNovelID = novel.id
                selectedChapterID = novel.chapters.first?.id
                withAnimation { workspaceModeRaw = WorkspaceMode.writing.rawValue }
                chapterListVisible = true
            }
            .environmentObject(store)
        }
        .onReceive(NotificationCenter.default.publisher(for: .newNovel)) { _ in
            showNewNovel = true
        }
    }

    // MARK: - 左侧活动栏（VSCode Activity Bar）

    private var activityBar: some View {
        VStack(spacing: 0) {
            activityFootButton(icon: "books.vertical", help: "返回书架 (⇧⌘L)") { showLibrary = true }
            Rectangle().fill(Color.gray.opacity(0.2)).frame(width: 24, height: 1).padding(.vertical, 6)
            ForEach(WorkspaceMode.allCases) { mode in
                activityButton(mode)
            }
            Spacer()
            activityFootButton(icon: "plus.circle", help: "新建小说") { showNewNovel = true }
            activityFootButton(icon: "gearshape", help: "设置") {
                NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
            }
        }
        .frame(width: 52)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private func activityButton(_ mode: WorkspaceMode) -> some View {
        let active = currentMode == mode
        return Button {
            withAnimation(.easeInOut(duration: 0.18)) {
                workspaceModeRaw = mode.rawValue
                if mode == .writing { chapterListVisible = true }
            }
        } label: {
            Image(systemName: mode.icon)
                .font(.system(size: 19, weight: .regular))
                .foregroundColor(active ? .accentColor : .secondary)
                .frame(width: 52, height: 44)
                .overlay(alignment: .leading) {
                    if active {
                        Rectangle().fill(Color.accentColor).frame(width: 2.5)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(mode.title)
    }

    private func activityFootButton(icon: String, help: String, action: @escaping () -> Void) -> some View {
        Button {
            action()
        } label: {
            Image(systemName: icon)
                .font(.system(size: 18))
                .foregroundColor(.secondary)
                .frame(width: 52, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
    }

    // MARK: - 工作区：只有「写作」分章节栏 + 写作栏，其余模块占满主区

    @ViewBuilder
    private var workspace: some View {
        if let novel = currentNovel {
            let nb = novelBinding(novel)
            switch currentMode {
            case .writing:
                writingWorkspace(novel: nb)
            case .mindmap:
                MindMapView(novel: nb)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .characters:
                CharactersView(novel: nb)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .world:
                WorldSettingsView(novel: nb)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .synopsis:
                SynopsisView(novel: nb)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        } else {
            EmptyStateView { showNewNovel = true }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    // MARK: - 写作模式：章节栏（可折叠 / 拖宽）+ 写作栏

    @ViewBuilder
    private func writingWorkspace(novel: Binding<Novel>) -> some View {
        HStack(spacing: 0) {
            if chapterListVisible && !focusMode {
                chapterSidebar(novel: novel)
                    .frame(width: CGFloat(chapterListWidth))
                    .transition(.move(edge: .leading).combined(with: .opacity))
            }

            ZStack(alignment: .topLeading) {
                WritingEditorView(novel: novel, selectedChapterID: $selectedChapterID)

                if !chapterListVisible && !focusMode {
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) { chapterListVisible = true }
                    } label: {
                        Image(systemName: "sidebar.left")
                            .font(.system(size: 15))
                            .foregroundColor(.secondary)
                            .padding(7)
                            .background(RoundedRectangle(cornerRadius: 6).fill(Color(nsColor: .controlBackgroundColor)))
                    }
                    .buttonStyle(.plain)
                    .padding(10)
                    .help("显示章节栏")
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func chapterSidebar(novel: Binding<Novel>) -> some View {
        VStack(spacing: 0) {
            HStack {
                Text("章节").font(.caption.weight(.semibold)).foregroundColor(.secondary)
                Spacer()
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) { chapterListVisible = false }
                } label: {
                    Image(systemName: "sidebar.left").font(.caption).foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                .help("收起章节栏")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            Divider()
            ChapterListView(novel: novel, selectedChapterID: $selectedChapterID)

            // 底部拖拽把手：左右拖动调节章节栏宽度
            Rectangle()
                .fill(Color.clear)
                .frame(height: 8)
                .overlay(alignment: .center) {
                    RoundedRectangle(cornerRadius: 2).fill(Color.secondary.opacity(0.35))
                        .frame(width: 36, height: 3)
                }
                .gesture(
                    DragGesture()
                        .onChanged { value in
                            if panelDragBase == 0 { panelDragBase = chapterListWidth }
                            chapterListWidth = min(max(panelDragBase + value.translation.width, 200), 460)
                        }
                        .onEnded { _ in panelDragBase = 0 }
                )
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .overlay(alignment: .trailing) {
            Rectangle().fill(Color.gray.opacity(0.18)).frame(width: 1)
        }
    }

    // MARK: - 详情头部

    private func detailHeader(novel: Binding<Novel>) -> some View {
        HStack(spacing: 16) {
            // 点击书名切换书籍
            Menu {
                ForEach(store.library.novels) { n in
                    Button {
                        selectedNovelID = n.id
                        selectedChapterID = n.chapters.first?.id
                    } label: {
                        Label(
                            n.title,
                            systemImage: n.id == novel.id ? "checkmark" : "book.closed"
                        )
                    }
                }
                if !store.library.novels.isEmpty { Divider() }
                Button { showLibrary = true } label: { Label("返回书架", systemImage: "books.vertical") }
                Button { showNewNovel = true } label: { Label("新建小说", systemImage: "plus") }
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Text(novel.wrappedValue.title).font(.headline)
                        Image(systemName: "chevron.down").font(.caption2).foregroundColor(.secondary)
                    }
                    Text("\(novel.wrappedValue.totalWords) 字 · \(novel.wrappedValue.chapters.count) 章 · 已完成 \(novel.wrappedValue.completedChapters)")
                        .font(.caption).foregroundColor(.secondary)
                }
                .contentShape(Rectangle())
            }
            .menuStyle(.borderlessButton)
            .help("切换书籍")

            Spacer()

            let goal = max(novel.wrappedValue.dailyGoal, 1)
            let pct = min(100, Int(Double(novel.wrappedValue.totalWords) / Double(goal) * 100))
            HStack(spacing: 6) {
                Text("今日目标").font(.caption).foregroundColor(.secondary)
                ProgressView(value: min(Double(novel.wrappedValue.totalWords), Double(goal)), total: Double(goal))
                    .frame(width: 90)
                Text("\(pct)%").font(.caption).monospacedDigit()
            }

            HStack(spacing: 4) {
                Image(systemName: saveIcon).foregroundColor(saveColor)
                Text(saveLabel).font(.caption).foregroundColor(.secondary)
            }

            Divider().frame(height: 20)

            Menu {
                Button { ExportService.export(novel: novel.wrappedValue, format: .txt) } label: {
                    Label("导出为 TXT", systemImage: "doc.text")
                }
                Button { ExportService.export(novel: novel.wrappedValue, format: .markdown) } label: {
                    Label("导出为 Markdown", systemImage: "doc.plaintext")
                }
            } label: {
                Image(systemName: "square.and.arrow.up")
            }
            .help("导出小说")

            Button {
                focusMode.toggle()
            } label: {
                Image(systemName: focusMode ? "rectangle.expand.vertical" : "rectangle.compress.vertical")
            }
            .help(focusMode ? "退出专注模式 (⇧⌘F)" : "专注模式 (⇧⌘F)")
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
    }

    // MARK: - 选择恢复与持久化

    private func restoreSelection() {
        let novels = store.library.novels
        let nid = store.library.lastOpenedNovelID
        if let nid, novels.contains(where: { $0.id == nid }) {
            selectedNovelID = nid
        } else {
            selectedNovelID = novels.first?.id
        }
        if let n = novels.first(where: { $0.id == selectedNovelID }) {
            if let cid = store.library.lastOpenedChapterID, n.chapters.contains(where: { $0.id == cid }) {
                selectedChapterID = cid
            } else {
                selectedChapterID = n.chapters.first?.id
            }
        }
    }

    private func persistSelection() {
        store.library.lastOpenedNovelID = selectedNovelID
        store.library.lastOpenedChapterID = selectedChapterID
        store.scheduleSave()
    }

    private func novelBinding(_ novel: Novel) -> Binding<Novel> {
        Binding(
            get: { store.library.novels.first { $0.id == novel.id } ?? novel },
            set: { store.updateNovel($0) }
        )
    }

    private var saveLabel: String {
        switch store.saveState {
        case .saved: return "已保存"
        case .saving: return "保存中"
        case .error: return "保存失败"
        }
    }

    private var saveIcon: String {
        switch store.saveState {
        case .saved: return "checkmark.circle.fill"
        case .saving: return "arrow.triangle.2.circlepath"
        case .error: return "exclamationmark.triangle.fill"
        }
    }

    private var saveColor: Color {
        switch store.saveState {
        case .saved: return .green
        case .saving: return .orange
        case .error: return .red
        }
    }
}

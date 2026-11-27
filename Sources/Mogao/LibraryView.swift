import SwiftUI
import AppKit

/// 书架首页：小说列表 + 新建 + 导入
struct LibraryView: View {
    @EnvironmentObject var store: Store
    @AppStorage("showLibrary") private var showLibrary = true
    @State private var showNewNovel = false
    @State private var searchText = ""
    @State private var importedSummary: String?
    @State private var novelToDelete: Novel?

    private let columns = [GridItem(.adaptive(minimum: 168, maximum: 220), spacing: 28)]

    private var filtered: [Novel] {
        let q = searchText.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return store.library.novels }
        return store.library.novels.filter {
            $0.title.localizedCaseInsensitiveContains(q) || $0.author.localizedCaseInsensitiveContains(q)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // 顶部工具栏
            HStack(spacing: 14) {
                Image(systemName: "books.vertical.fill")
                    .font(.title2).foregroundColor(.accentColor)
                VStack(alignment: .leading, spacing: 2) {
                    Text("墨稿 · 书架").font(.title2.bold())
                    Text("\(store.library.novels.count) 部作品 · 共 \(totalWords) 字")
                        .font(.caption).foregroundColor(.secondary)
                }
                Spacer()

                TextField("搜索书名或作者", text: $searchText)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 200)

                Button { importNovels() } label: {
                    Label("导入小说", systemImage: "square.and.arrow.down")
                }
                .help("从 TXT / Markdown 文件导入")

                Button { showNewNovel = true } label: {
                    Label("新建小说", systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(24)

            Divider()

            if filtered.isEmpty {
                emptyView
            } else {
                ScrollView {
                    LazyVGrid(columns: columns, alignment: .leading, spacing: 30) {
                        ForEach(filtered) { novel in
                            NovelCard(novel: novel)
                                .onTapGesture { open(novel) }
                                .contextMenu {
                                    Button { open(novel) } label: { Label("打开", systemImage: "book.open") }
                                    Divider()
                                    Button(role: .destructive) { novelToDelete = novel } label: {
                                        Label("删除", systemImage: "trash")
                                    }
                                }
                        }
                    }
                    .padding(30)
                }
            }
        }
        .frame(minWidth: 760, minHeight: 520)
        .themeSurface()
        .sheet(isPresented: $showNewNovel) {
            NewNovelSheet { novel in open(novel) }
                .environmentObject(store)
        }
        .alert("导入结果", isPresented: Binding(
            get: { importedSummary != nil },
            set: { if !$0 { importedSummary = nil } }
        )) {
            Button("好", role: .cancel) { }
        } message: {
            Text(importedSummary ?? "")
        }
        .confirmationDialog(
            "删除「\(novelToDelete?.title ?? "")」？",
            isPresented: Binding(
                get: { novelToDelete != nil },
                set: { if !$0 { novelToDelete = nil } }
            )
        ) {
            Button("删除", role: .destructive) {
                if let n = novelToDelete { store.deleteNovel(n.id) }
                novelToDelete = nil
            }
            Button("取消", role: .cancel) { novelToDelete = nil }
        }
        .onReceive(NotificationCenter.default.publisher(for: .importNovel)) { _ in
            importNovels()
        }
    }

    private var totalWords: Int {
        store.library.novels.reduce(0) { $0 + $1.totalWords }
    }

    private var emptyView: some View {
        VStack(spacing: 18) {
            Image(systemName: searchText.isEmpty ? "books.vertical.fill" : "magnifyingglass")
                .font(.system(size: 52)).foregroundColor(.accentColor.opacity(0.5))
            if searchText.isEmpty {
                Text("书架空空").font(.title2.bold())
                Text("新建一部小说，或导入已有的 TXT / Markdown 作品。")
                    .foregroundColor(.secondary).multilineTextAlignment(.center)
                HStack(spacing: 12) {
                    Button { showNewNovel = true } label: { Label("新建小说", systemImage: "plus") }
                        .buttonStyle(.borderedProminent)
                    Button { importNovels() } label: { Label("导入小说", systemImage: "square.and.arrow.down") }
                }
            } else {
                Text("没有找到匹配的作品").foregroundColor(.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - 打开 / 导入

    private func open(_ novel: Novel) {
        store.library.lastOpenedNovelID = novel.id
        store.library.lastOpenedChapterID = novel.chapters.first?.id
        store.saveNow()
        withAnimation { showLibrary = false }
    }

    private func importNovels() {
        let urls = ImportService.chooseFiles()
        guard !urls.isEmpty else { return }
        var imported: [Novel] = []
        for url in urls {
            guard let parsed = ImportService.importFile(url) else { continue }
            let novel = ImportService.makeNovel(from: parsed)
            imported.append(novel)
        }
        guard !imported.isEmpty else {
            importedSummary = "未能读取所选文件，请确认是 UTF-8 编码的 TXT 或 Markdown 文件。"
            return
        }
        store.addNovels(imported)
        let chapterTotal = imported.reduce(0) { $0 + $1.chapters.count }
        importedSummary = "成功导入 \(imported.count) 部作品，共 \(chapterTotal) 章。如需导入，可继续添加。"
    }
}

// MARK: - 书籍卡片

private struct NovelCard: View {
    let novel: Novel

    private var coverColors: [Color] {
        // 依据 id 稳定取色，避免每次渲染变化
        let palettes: [[Color]] = [
            [.blue, .cyan], [.purple, .pink], [.orange, .yellow],
            [.green, .mint], [.indigo, .purple], [.brown, .orange]
        ]
        return palettes[abs(novel.id.hashValue) % palettes.count]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // 封面
            ZStack(alignment: .bottomLeading) {
                LinearGradient(
                    colors: coverColors,
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
                VStack(alignment: .leading, spacing: 4) {
                    Text(novel.title)
                        .font(.system(size: 17, weight: .bold, design: .serif))
                        .foregroundColor(.white)
                        .lineLimit(2)
                        .shadow(radius: 1)
                    if !novel.author.isEmpty {
                        Text(novel.author)
                            .font(.caption).foregroundColor(.white.opacity(0.85))
                            .lineLimit(1)
                    }
                }
                .padding(12)
            }
            .frame(height: 200)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Color.secondary.opacity(0.15), lineWidth: 0.5)
            )
            .shadow(color: .black.opacity(0.12), radius: 5, x: 0, y: 3)

            // 信息
            VStack(alignment: .leading, spacing: 3) {
                Text(novel.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                Text("\(novel.totalWords) 字 · \(novel.chapters.count) 章")
                    .font(.caption).foregroundColor(.secondary)
                Text("更新于 \(novel.updatedAt.shortDate)")
                    .font(.caption2).foregroundColor(.secondary)
            }
            .padding(.top, 10)
        }
        .contentShape(Rectangle())
        .onHover { hovering in
            if hovering { NSCursor.pointingHand.push() } else { NSCursor.pointingHand.pop() }
        }
    }
}

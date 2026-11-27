import SwiftUI

// MARK: - 大纲视图

struct OutlineView: View {
    @Binding var novel: Novel
    @Binding var selectedChapterID: UUID?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // 按卷分组展示大纲
                ForEach(novel.volumes) { volume in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Image(systemName: "folder.fill").foregroundColor(.accentColor)
                            TextField("卷标题", text: volumeTitleBinding(volume))
                                .font(.title3.bold()).textFieldStyle(.plain)
                        }
                        ForEach(chapterIndices(in: volume.id), id: \.self) { idx in
                            outlineCard(index: idx)
                        }
                    }
                }

                // 未分卷章节
                if hasUnassigned {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("未分卷").font(.title3.bold()).foregroundColor(.secondary)
                        ForEach(chapterIndices(in: nil), id: \.self) { idx in
                            outlineCard(index: idx)
                        }
                    }
                }
            }
            .padding(24)
        }
    }

    private func outlineCard(index: Int) -> some View {
        let chapter = novel.chapters[index]
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Circle().fill(statusColor(chapter.status)).frame(width: 8, height: 8)
                TextField("章节标题", text: Binding(
                    get: { novel.chapters[index].title },
                    set: { novel.chapters[index].title = $0 }
                ))
                .font(.headline).textFieldStyle(.plain)
                Spacer()
                Text("\(chapter.wordCount) 字").font(.caption).foregroundColor(.secondary)
            }
            TextEditor(text: Binding(
                get: { novel.chapters[index].outline },
                set: { novel.chapters[index].outline = $0 }
            ))
            .font(.system(size: 14))
            .frame(minHeight: 70)
            .padding(8)
            .background(RoundedRectangle(cornerRadius: 6).fill(Color(nsColor: .controlBackgroundColor)))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.gray.opacity(0.2), lineWidth: 0.5))
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color(nsColor: .controlBackgroundColor).opacity(0.5)))
        .onTapGesture { selectedChapterID = chapter.id }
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

    private func volumeTitleBinding(_ volume: Volume) -> Binding<String> {
        Binding(
            get: { novel.volumes.first { $0.id == volume.id }?.title ?? volume.title },
            set: { new in
                if let i = novel.volumes.firstIndex(where: { $0.id == volume.id }) {
                    novel.volumes[i].title = new
                }
            }
        )
    }
}

// MARK: - 人物视图

struct CharactersView: View {
    @Binding var novel: Novel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("人物").font(.title2.bold())
                    Spacer()
                    Button {
                        novel.characters.append(CharacterProfile())
                    } label: {
                        Label("添加人物", systemImage: "plus")
                    }
                }

                ForEach($novel.characters) { $person in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Image(systemName: "person.circle.fill").font(.title2).foregroundColor(.accentColor)
                            TextField("姓名", text: $person.name).font(.headline).textFieldStyle(.plain)
                            Spacer()
                            Button(role: .destructive) {
                                novel.characters.removeAll { $0.id == person.id }
                            } label: { Image(systemName: "trash") }.buttonStyle(.plain)
                        }
                        TextField("身份 / 角色", text: $person.role).textFieldStyle(.roundedBorder)
                        TextField("一句话简介", text: $person.summary).textFieldStyle(.roundedBorder)
                        TextEditor(text: $person.detail)
                            .font(.system(size: 13))
                            .frame(minHeight: 80)
                            .padding(6)
                            .background(RoundedRectangle(cornerRadius: 6).fill(Color(nsColor: .controlBackgroundColor)))
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color(nsColor: .controlBackgroundColor).opacity(0.5)))
                }

                if novel.characters.isEmpty {
                    Text("还没有人物设定，点击「添加人物」开始").foregroundColor(.secondary).padding(.vertical, 30)
                }
            }
            .padding(24)
        }
    }
}

// MARK: - 世界设定视图

struct WorldSettingsView: View {
    @Binding var novel: Novel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("世界设定").font(.title2.bold())
                    Spacer()
                    Button {
                        novel.settings.append(WorldSetting())
                    } label: {
                        Label("添加设定", systemImage: "plus")
                    }
                }

                ForEach($novel.settings) { $setting in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            TextField("设定标题", text: $setting.title).font(.headline).textFieldStyle(.plain)
                            Spacer()
                            Button(role: .destructive) {
                                novel.settings.removeAll { $0.id == setting.id }
                            } label: { Image(systemName: "trash") }.buttonStyle(.plain)
                        }
                        TextEditor(text: $setting.content)
                            .font(.system(size: 13))
                            .frame(minHeight: 100)
                            .padding(6)
                            .background(RoundedRectangle(cornerRadius: 6).fill(Color(nsColor: .controlBackgroundColor)))
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color(nsColor: .controlBackgroundColor).opacity(0.5)))
                }

                if novel.settings.isEmpty {
                    Text("还没有世界设定，点击「添加设定」开始").foregroundColor(.secondary).padding(.vertical, 30)
                }
            }
            .padding(24)
        }
    }
}

// MARK: - 简介视图

struct SynopsisView: View {
    @Binding var novel: Novel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("小说信息").font(.title2.bold())

                Form {
                    TextField("书名", text: $novel.title)
                    TextField("作者", text: $novel.author)
                    TextField("类型 / 标签", text: $novel.genre)
                    Stepper("每日字数目标：\(novel.dailyGoal) 字", value: $novel.dailyGoal, in: 100...100000, step: 100)
                }
                .frame(minHeight: 160)

                VStack(alignment: .leading, spacing: 8) {
                    Text("内容简介").font(.headline)
                    TextEditor(text: $novel.synopsis)
                        .font(.system(size: 14))
                        .frame(minHeight: 160)
                        .padding(8)
                        .background(RoundedRectangle(cornerRadius: 6).fill(Color(nsColor: .controlBackgroundColor)))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.gray.opacity(0.2), lineWidth: 0.5))
                }

                HStack {
                    Text("创建于 \(novel.createdAt.chineseDateTime)").font(.caption).foregroundColor(.secondary)
                    Spacer()
                    Text("总字数 \(novel.totalWords)").font(.caption).foregroundColor(.secondary)
                }
            }
            .padding(24)
        }
    }
}

// MARK: - 空状态

struct EmptyStateView: View {
    let onCreate: () -> Void
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "book.closed.fill").font(.system(size: 56)).foregroundColor(.accentColor.opacity(0.6))
            Text("开始你的创作").font(.title2.bold())
            Text("新建一部小说，规划章节，记录人物与世界观。所有内容都保存在本机。")
                .foregroundColor(.secondary).multilineTextAlignment(.center).frame(maxWidth: 360)
            Button("新建小说", action: onCreate).controlSize(.large).buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - 新建小说弹窗

struct NewNovelSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    let onCreated: (Novel) -> Void

    var body: some View {
        VStack(spacing: 20) {
            Text("新建小说").font(.title2.bold())
            TextField("小说标题", text: $title)
                .textFieldStyle(.roundedBorder)
                .frame(width: 320)
                .onSubmit { create() }
            HStack {
                Button("取消") { dismiss() }
                Button("创建") { create() }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
            }
        }
        .padding(32)
        .frame(width: 400)
    }

    private func create() {
        let novel = store.createNovel(title: title.trimmingCharacters(in: .whitespaces).isEmpty ? "未命名小说" : title)
        onCreated(novel)
        dismiss()
    }
}

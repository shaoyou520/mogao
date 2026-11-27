import SwiftUI
import AppKit

// MARK: - 脑图画布（支持拖拽节点、连线、增删改）

struct MindMapView: View {
    @Binding var novel: Novel
    @AppStorage("mindMapZoom") private var zoom: Double = 1.0

    @State private var selectedMapID: UUID?
    @State private var selectedNodeID: UUID?
    @State private var connectingFrom: UUID? = nil

    private var currentMap: MindMap? {
        novel.mindMaps.first { $0.id == selectedMapID } ?? novel.mindMaps.first
    }

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            Divider()
            if let map = currentMap {
                MindMapCanvas(
                    map: mapBinding(map),
                    selectedNodeID: $selectedNodeID,
                    connectingFrom: $connectingFrom,
                    zoom: $zoom
                )
                inspector
            } else {
                emptyMapState
            }
        }
        .onAppear {
            if selectedMapID == nil { selectedMapID = novel.mindMaps.first?.id }
        }
    }

    // MARK: 工具栏

    private var toolbar: some View {
        HStack(spacing: 12) {
            if !novel.mindMaps.isEmpty {
                Picker("", selection: Binding(
                    get: { selectedMapID ?? novel.mindMaps.first?.id ?? UUID() },
                    set: { selectedMapID = $0 }
                )) {
                    ForEach(novel.mindMaps) { m in
                        Text(m.title).tag(m.id)
                    }
                }
                .pickerStyle(.menu)
                .frame(maxWidth: 200)
            }

            Button { addMap() } label: { Image(systemName: "rectangle.stack.badge.plus") }
                .help("新建脑图")

            if let map = currentMap {
                Button { renameMap(map) } label: { Image(systemName: "pencil") }.help("重命名脑图")
                Button(role: .destructive) { deleteMap(map) } label: { Image(systemName: "trash") }.help("删除脑图")
            }

            Divider().frame(height: 20)

            Button { addNode() } label: { Label("节点", systemImage: "plus.circle") }.help("添加节点")
            Button {
                connectingFrom = selectedNodeID
            } label: {
                Label("连线", systemImage: connectingFrom == nil ? "line.diagonal" : "linking")
            }
            .disabled(selectedNodeID == nil && connectingFrom == nil)
            .help(connectingFrom == nil ? "选中起点节点后点击连线，再点终点节点" : "现在点击一个节点作为终点")

            if selectedNodeID != nil {
                Button(role: .destructive) { deleteSelectedNode() } label: {
                    Label("删除节点", systemImage: "minus.circle")
                }
            }

            Spacer()

            HStack(spacing: 4) {
                Image(systemName: "minus.magnifyingglass")
                Slider(value: $zoom, in: 0.5...1.5, step: 0.1).frame(width: 100)
                Image(systemName: "plus.magnifyingglass")
                Text("\(Int(zoom * 100))%").font(.caption).monospacedDigit()
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
    }

    // MARK: 节点编辑面板

    private var inspector: some View {
        NodeInspector(node: selectedNodeBinding)
    }

    private var selectedNodeBinding: Binding<MindNode?> {
        Binding(
            get: {
                guard let map = currentMap, let id = selectedNodeID else { return nil }
                return map.nodes.first { $0.id == id }
            },
            set: { newValue in
                guard let map = currentMap, let id = selectedNodeID,
                      let idx = map.nodes.firstIndex(where: { $0.id == id }),
                      let updated = newValue else { return }
                var m = map
                m.nodes[idx] = updated
                if let mi = novel.mindMaps.firstIndex(where: { $0.id == map.id }) {
                    novel.mindMaps[mi] = m
                }
            }
        )
    }

    private var emptyMapState: some View {
        VStack(spacing: 16) {
            Image(systemName: "mindmap").font(.system(size: 48)).foregroundColor(.accentColor.opacity(0.6))
            Text("用脑图梳理你的故事").font(.title3.bold())
            Text("创建脑图，拖动节点组织情节、人物与主线的关系。")
                .foregroundColor(.secondary).multilineTextAlignment(.center)
            Button("新建脑图") { addMap() }.buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: 数据操作

    private func mapBinding(_ map: MindMap) -> Binding<MindMap> {
        Binding(
            get: { novel.mindMaps.first { $0.id == map.id } ?? map },
            set: { new in
                if let i = novel.mindMaps.firstIndex(where: { $0.id == map.id }) {
                    novel.mindMaps[i] = new
                }
            }
        )
    }

    private func addMap() {
        let root = MindNode(title: "中心主题", x: 460, y: 320, color: "purple")
        let m = MindMap(title: "新脑图 \(novel.mindMaps.count + 1)", nodes: [root])
        novel.mindMaps.append(m)
        selectedMapID = m.id
        selectedNodeID = root.id
    }

    private func renameMap(_ map: MindMap) {
        let alert = NSAlert()
        alert.messageText = "重命名脑图"
        alert.addButton(withTitle: "确定")
        alert.addButton(withTitle: "取消")
        let tf = NSTextField(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
        tf.stringValue = map.title
        alert.accessoryView = tf
        if alert.runModal() == .alertFirstButtonReturn {
            if let i = novel.mindMaps.firstIndex(where: { $0.id == map.id }) {
                novel.mindMaps[i].title = tf.stringValue
            }
        }
    }

    private func deleteMap(_ map: MindMap) {
        novel.mindMaps.removeAll { $0.id == map.id }
        selectedMapID = novel.mindMaps.first?.id
        selectedNodeID = nil
    }

    private func addNode() {
        guard var map = currentMap else { return }
        let count = map.nodes.count
        var node = MindNode(title: "新节点 \(count + 1)", x: 460 + Double((count % 4) * 40), y: 200 + Double(count * 70))
        map.nodes.append(node)
        if let parent = selectedNodeID {
            map.edges.append(MindEdge(from: parent, to: node.id))
        }
        if let i = novel.mindMaps.firstIndex(where: { $0.id == map.id }) {
            novel.mindMaps[i] = map
        }
        node = map.nodes.last!
        selectedNodeID = node.id
    }

    private func deleteSelectedNode() {
        guard var map = currentMap, let id = selectedNodeID else { return }
        map.nodes.removeAll { $0.id == id }
        map.edges.removeAll { $0.from == id || $0.to == id }
        if let i = novel.mindMaps.firstIndex(where: { $0.id == map.id }) {
            novel.mindMaps[i] = map
        }
        selectedNodeID = nil
    }
}

// MARK: - 脑图画布

struct MindMapCanvas: View {
    @Binding var map: MindMap
    @Binding var selectedNodeID: UUID?
    @Binding var connectingFrom: UUID?
    @Binding var zoom: Double

    private let canvasW: CGFloat = 2000
    private let canvasH: CGFloat = 1400
    private let nodeW: CGFloat = 150
    private let nodeH: CGFloat = 52

    var body: some View {
        GeometryReader { geo in
            ScrollView([.horizontal, .vertical]) {
                ZStack(alignment: .topLeading) {
                    // 网格背景
                    Canvas { context, size in
                        context.stroke(Path { p in
                            for x in stride(from: 0, to: size.width, by: 40) {
                                p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x, y: size.height))
                            }
                            for y in stride(from: 0, to: size.height, by: 40) {
                                p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: size.width, y: y))
                            }
                        }, with: .color(Color.gray.opacity(0.12)), lineWidth: 1)
                    }
                    .frame(width: canvasW * zoom, height: canvasH * zoom)

                    // 连线层
                    ForEach(map.edges) { edge in
                        if let from = node(for: edge.from), let to = node(for: edge.to) {
                            MindEdgeShape(
                                from: edgeCenter(from),
                                to: edgeCenter(to)
                            )
                            .stroke(Color.accentColor.opacity(0.5), lineWidth: 2)
                        }
                    }

                    // 节点层
                    ForEach($map.nodes) { $node in
                        MindNodeView(
                            node: $node,
                            isSelected: selectedNodeID == node.id,
                            nodeW: nodeW, nodeH: nodeH,
                            onSelect: {
                                if let from = connectingFrom, from != node.id {
                                    addEdge(from: from, to: node.id)
                                    connectingFrom = nil
                                }
                                selectedNodeID = node.id
                            }
                        )
                        .position(x: CGFloat(node.x) * zoom + nodeW / 2, y: CGFloat(node.y) * zoom + nodeH / 2)
                    }
                }
                .frame(width: canvasW * zoom, height: canvasH * zoom)
                .scaleEffect(1)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    private func node(for id: UUID) -> MindNode? {
        map.nodes.first { $0.id == id }
    }

    private func edgeCenter(_ node: MindNode) -> CGPoint {
        CGPoint(x: CGFloat(node.x) * zoom + nodeW / 2, y: CGFloat(node.y) * zoom + nodeH / 2)
    }

    private func addEdge(from: UUID, to: UUID) {
        let exists = map.edges.contains { $0.from == from && $0.to == to }
        if !exists { map.edges.append(MindEdge(from: from, to: to)) }
    }
}

// MARK: - 单个节点（可拖拽）

struct MindNodeView: View {
    @Binding var node: MindNode
    let isSelected: Bool
    let nodeW: CGFloat
    let nodeH: CGFloat
    let onSelect: () -> Void
    @GestureState private var dragOffset: CGSize = .zero

    private var color: Color {
        switch node.color {
        case "green": return .green
        case "orange": return .orange
        case "purple": return .purple
        case "red": return .red
        case "gray": return .gray
        default: return .blue
        }
    }

    var body: some View {
        VStack(spacing: 2) {
            Text(node.title).font(.system(size: 13, weight: .semibold)).lineLimit(1)
            if !node.note.isEmpty {
                Text(node.note).font(.system(size: 10)).foregroundColor(.secondary).lineLimit(1)
            }
        }
        .frame(width: nodeW, height: nodeH)
        .background(RoundedRectangle(cornerRadius: 10).fill(color.opacity(0.18)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(isSelected ? color : color.opacity(0.5), lineWidth: isSelected ? 2.5 : 1))
        .contentShape(RoundedRectangle(cornerRadius: 10))
        .onTapGesture(perform: onSelect)
        .gesture(
            DragGesture()
                .updating($dragOffset) { value, state, _ in
                    state = value.translation
                }
                .onEnded { value in
                    node.x += Double(value.translation.width)
                    node.y += Double(value.translation.height)
                    onSelect()
                }
        )
        .offset(x: dragOffset.width, y: dragOffset.height)
    }
}

// MARK: - 节点编辑面板

struct NodeInspector: View {
    @Binding var node: MindNode?

    private let colors: [(key: String, color: Color)] = [
        ("blue", .blue), ("green", .green), ("orange", .orange), ("purple", .purple), ("red", .red), ("gray", .gray)
    ]

    var body: some View {
        Group {
            if var current = node {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("节点编辑").font(.caption).foregroundColor(.secondary).textCase(.uppercase)
                        Spacer()
                        HStack(spacing: 6) {
                            ForEach(colors, id: \.key) { c in
                                Circle()
                                    .fill(c.color)
                                    .frame(width: 16, height: 16)
                                    .overlay(
                                        Circle().stroke(current.color == c.key ? Color.primary : Color.clear, lineWidth: 2)
                                    )
                                    .onTapGesture {
                                        current.color = c.key
                                        node = current
                                    }
                            }
                        }
                    }
                    HStack(spacing: 12) {
                        TextField("节点标题", text: Binding(
                            get: { current.title },
                            set: { current.title = $0; node = current }
                        ))
                        .textFieldStyle(.roundedBorder)
                        TextField("备注", text: Binding(
                            get: { current.note },
                            set: { current.note = $0; node = current }
                        ))
                        .textFieldStyle(.roundedBorder)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .background(Color(nsColor: .controlBackgroundColor).opacity(0.4))
            }
        }
    }
}

// MARK: - 贝塞尔连线

struct MindEdgeShape: Shape {
    let from: CGPoint
    let to: CGPoint
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: from)
        let midX = (from.x + to.x) / 2
        p.addCurve(to: to, control1: CGPoint(x: midX, y: from.y), control2: CGPoint(x: midX, y: to.y))
        return p
    }
}

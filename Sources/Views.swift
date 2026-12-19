import SwiftUI

@MainActor final class Store: ObservableObject {
    @Published private(set) var board = Board()
    @Published var error: String?
    private let file = URL.applicationSupportDirectory.appending(path: "WorkTracker/board.json")
    private(set) var locked = false

    init() {
        do { board = try Board.load(file) }
        catch {
            locked = true
            self.error = "Couldn’t read \(file.path). Changes are disabled to protect your saved tasks. \(error.localizedDescription)"
        }
    }

    func change(_ edit: (inout Board) -> Void) {
        guard !locked else { return }
        var next = board
        edit(&next)
        do {
            try next.save(file)
            board = next
            error = nil
        } catch { self.error = "Couldn’t save. \(error.localizedDescription)" }
    }

}

private struct NotebookPaper: View {
    var body: some View {
        Canvas { context, size in
            let ink = GraphicsContext.Shading.color(.black)
            func line(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ gray: Double) {
                context.fill(Path(CGRect(x: x, y: y, width: w, height: h)), with: .color(Color(white: gray)))
            }
            line(29, 0, 1, size.height, 0.58)
            line(32, 0, 0.5, size.height, 0.68)
            for y in stride(from: CGFloat(18), to: size.height - 6, by: 26) {
                context.fill(Path(ellipseIn: CGRect(x: 13, y: y-4, width: 8, height: 8)), with: ink)
                context.fill(Path(roundedRect: CGRect(x: 0, y: y-2, width: 18, height: 4), cornerRadius: 2), with: ink)
                line(2, y-1, 14, 0.7, 0.65)
            }
        }
        .background(RoundedRectangle(cornerRadius: 5).fill(.white)
            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(.black, lineWidth: 1.4))
            .shadow(color: .black.opacity(0.35), radius: 1, x: 1, y: 2).padding(.leading, 6))
        .allowsHitTesting(false)
    }
}

private func heading(_ size: CGFloat) -> Font { .custom("BradleyHandITCTT-Bold", size: size) }
private let captionFont = Font.system(size: 11, weight: .semibold, design: .monospaced)

private struct TabStrip: View {
    @ObservedObject var store: Store
    @State private var naming = false
    @State private var creating = false
    @State private var deleting = false

    var body: some View {
        let board = store.board
        HStack(spacing: 12) {
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(board.tabs) { tab in
                            let active = tab.id == board.selectedID
                            Button {
                                store.change { $0.select(tab.id) }
                            } label: {
                                Text(tab.name).font(.system(size: 14, weight: .semibold, design: .serif))
                                    .lineLimit(1).fixedSize(horizontal: true, vertical: false).padding(.horizontal, 12).frame(minWidth: 80)
                                    .frame(height: 28).contentShape(Rectangle())
                            }.buttonStyle(.plain).help(tab.name)
                            .background(active ? Color(white: 0.93) : .white)
                            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(.black.opacity(active ? 1 : 0.3), lineWidth: active ? 2 : 1))
                            .id(tab.id)
                        }
                    }
                }
                .onAppear { proxy.scrollTo(board.selectedID) }
                .onChange(of: board.selectedID) { _, id in
                    withAnimation { proxy.scrollTo(id) }
                }
            }
            Button {
                creating = true
                naming = true
            } label: { Label("New tab", systemImage: "plus") }
            Menu {
                Button("Rename tab…") {
                    creating = false
                    naming = true
                }
                Button("Delete tab…", role: .destructive) { deleting = true }.disabled(board.tabs.count == 1)
            } label: { Image(systemName: "ellipsis.circle") }
                .menuStyle(.borderlessButton).fixedSize().help("Manage current tab")
        }
        .sheet(isPresented: $naming) {
            TabNameSheet(store: store, creating: creating)
        }
        .alert("Delete this tab?", isPresented: $deleting) {
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive) { store.change { $0.deleteCurrent() } }
        } message: { Text("“\(board.current.name)” and all its tasks and subtasks will be permanently deleted.") }
    }
}

private struct TabNameSheet: View {
    @ObservedObject var store: Store
    let creating: Bool
    @State private var name: String
    @Environment(\.dismiss) private var dismiss

    init(store: Store, creating: Bool) {
        self.store = store
        self.creating = creating
        _name = State(initialValue: creating ? "" : store.board.current.name)
    }

    private var title: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var duplicate: Bool {
        store.board.tabs.contains {
            (creating || $0.id != store.board.selectedID) && $0.name.caseInsensitiveCompare(title) == .orderedSame
        }
    }

    private func save() {
        let value = title
        guard !value.isEmpty, !duplicate else { return }
        store.change { board in
            if creating { board.addTab(value) } else { board.current.name = value }
        }
        if store.error == nil { dismiss() }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(creating ? "New tab" : "Rename tab").font(heading(26))
            TextField("Tab name", text: $name).textFieldStyle(.roundedBorder)
            if duplicate { Text("That name is already in use.").font(.caption) }
            if let error = store.error { Text(error).font(.caption) }
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button(creating ? "Create" : "Rename", action: save)
                    .keyboardShortcut(.defaultAction).disabled(title.isEmpty || duplicate)
            }
        }.padding(24).frame(width: 360).background(.white).tint(.black)
    }
}

struct AdminView: View {
    @ObservedObject var store: Store
    let fillDisplay: () -> Void
    @State private var drafts: [UUID: String] = [:]
    private var draft: String { drafts[store.board.selectedID] ?? "" }
    @State private var editing: ActionItem?
    @State private var deleting: ActionItem?
    @State private var addingChild = false
    @State private var collapsed = Set<UUID>()
    @State private var revised = ""
    @FocusState private var focused: Bool
    @FocusState private var titleFocused: Bool

    func add() {
        store.change { $0.current.add(draft) }
        if store.error == nil { drafts[store.board.selectedID] = nil }
        focused = true
    }

    private var cleanTitle: String {
        revised.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func saveTitle(for task: ActionItem, keepOpen: Bool = false) {
        let title = cleanTitle
        if title.isEmpty {
            if addingChild && !keepOpen { editing = nil }
            return
        }
        store.change { board in
            if addingChild { board.current.add(title, under: task.id) }
            else if let i = board.current.items.firstIndex(where: { $0.id == task.id }) {
                board.current.items[i].title = title
            }
        }
        guard store.error == nil else { return }
        collapsed.remove(task.id)
        if keepOpen {
            revised = ""
            titleFocused = true
        } else {
            editing = nil
        }
    }

    var body: some View {
        let board = store.board
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                TabStrip(store: store)
                Button(action: fillDisplay) {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                }.buttonStyle(.plain).help("Toggle full screen").accessibilityLabel("Toggle full screen")
            }.padding(.leading, 44).padding(.trailing, 14).frame(height: 44)
            HStack(spacing: 12) {
                Text("Work Items").font(heading(22)).lineLimit(1).minimumScaleFactor(0.65).layoutPriority(1)
                let count = board.current.openSubitemCount
                let subitems = "\(count) \(count == 1 ? "SUBITEM" : "SUBITEMS") OPEN"
                let open = "\(board.current.pending.count) OPEN"
                let done = "\(board.current.completed.count) DONE"
                ViewThatFits(in: .horizontal) {
                    Text("\(open) · \(subitems) · \(done)").fixedSize()
                    Text("\(open) · \(subitems)\n\(done)").fixedSize()
                }
                .font(captionFont)
                .help("Open subitems include every nesting level, even in collapsed lists.")
                Divider().frame(height: 18)
                TextField("Add a work item", text: Binding(get: { drafts[board.selectedID] ?? "" }, set: { drafts[board.selectedID] = $0 }))
                    .textFieldStyle(.plain).focused($focused).onSubmit(add)
                    .font(.system(size: 14, design: .serif)).frame(minWidth: 125)
                Button("Add", systemImage: "plus", action: add).buttonStyle(.borderedProminent)
                    .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.leading, 44).padding(.trailing, 14).frame(height: 38)
            .overlay(alignment: .bottom) {
                VStack(spacing: 2) { Rectangle().frame(height: 1); Rectangle().frame(height: 1) }
            }
            if let error = store.error { Text(error).bold().textSelection(.enabled) }
            if board.current.items.isEmpty {
                Label("Add your first work item above and press Return.", systemImage: "checklist")
                    .font(.system(size: 14, design: .serif)).foregroundStyle(.secondary)
                    .padding(.leading, 46).padding(.top, 14)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            } else {
                checklist(board.current)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(NotebookPaper().padding(.leading, -6))
        .foregroundStyle(.black).tint(.black)
        .environment(\.colorScheme, .light)
        .disabled(store.locked)
        .onAppear { focused = true }
        .sheet(item: $editing) { task in
            VStack(alignment: .leading, spacing: 16) {
                Text(addingChild ? "Add subtask" : "Edit work item").font(heading(27))
                if addingChild { Label(task.title, systemImage: "arrow.turn.down.right").lineLimit(2) }
                TextField("Task title", text: $revised)
                    .textFieldStyle(.roundedBorder)
                    .focused($titleFocused)
                    .onAppear { titleFocused = true }
                if let error = store.error { Text(error).font(.caption) }
                HStack {
                    Button("Cancel") { editing = nil }.keyboardShortcut(.cancelAction)
                    Spacer()
                    if addingChild {
                        Button("Save and add") { saveTitle(for: task, keepOpen: true) }
                            .keyboardShortcut(.defaultAction)
                            .disabled(cleanTitle.isEmpty)
                        Button("Done") { saveTitle(for: task) }
                            .keyboardShortcut(.return, modifiers: .command)
                    } else {
                        Button("Save") { saveTitle(for: task) }
                            .keyboardShortcut(.defaultAction)
                            .disabled(cleanTitle.isEmpty)
                    }
                }
            }.padding(24).frame(width: 400).background(.white).tint(.black).environment(\.colorScheme, .light)
        }
        .alert("Delete this item and all its subtasks?", isPresented: presented($deleting), presenting: deleting) { task in
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive) { store.change { $0.current.delete(task) } }
        } message: { task in Text(task.title) }
    }

    func presented(_ item: Binding<ActionItem?>) -> Binding<Bool> {
        Binding(get: { item.wrappedValue != nil }, set: { if !$0 { item.wrappedValue = nil } })
    }

    private func checklist(_ tab: TaskTab) -> some View {
        GeometryReader { bounds in
            let rows = tab.checklist(collapsed: collapsed)
            let layout = ChecklistLayout(size: bounds.size, count: rows.count)
            ScrollView {
                HStack(alignment: .top, spacing: 0) {
                    ForEach(0..<layout.columns, id: \.self) { column in
                        let start = min(rows.count, column * layout.perColumn)
                        let end = min(rows.count, start + layout.perColumn)
                        LazyVStack(alignment: .leading, spacing: 0) {
                            if rows.isEmpty {
                                Text("No work items yet").font(heading(18)).padding(10)
                            }
                            ForEach(rows[start..<end]) { row in
                                entry(row, layout)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: layout.bodyHeight, alignment: .topLeading)
                        .overlay(alignment: .leading) {
                            if column > 0 { Rectangle().fill(.black.opacity(0.3)).frame(width: 1) }
                        }
                    }
                }
                .padding(.leading, 33).padding(.trailing, 6)
                .background(Canvas { context, area in
                    for y in stride(from: layout.pitch - 1, to: area.height, by: layout.pitch) {
                        context.fill(Path(CGRect(x: 0, y: y, width: area.width, height: 0.6)), with: .color(.black.opacity(0.18)))
                    }
                })
            }.id(tab.id)
        }
    }

    private func entry(_ row: TaskRow, _ layout: ChecklistLayout) -> some View {
        let task = row.item
        return HStack(spacing: 5) {
            Button {
                if collapsed.contains(task.id) { collapsed.remove(task.id) }
                else { collapsed.insert(task.id) }
            } label: {
                Image(systemName: collapsed.contains(task.id) ? "chevron.right" : "chevron.down")
                    .font(.caption.bold()).frame(width: 14)
            }.opacity(row.childCount > 0 ? 1 : 0).disabled(row.childCount == 0)
            .help("Show or hide subtasks")
            Button {
                store.change { $0.current.toggle(task) }
            } label: {
                Image(systemName: task.done ? "checkmark.square" : "square").font(.system(size: 12))
                    .foregroundStyle(Color.black)
            }.accessibilityLabel(task.done ? "Reopen \(task.title)" : "Complete \(task.title)")
            Text(task.title).font(.system(size: layout.fontSize, weight: row.childCount > 0 ? .semibold : .regular, design: .serif)).strikethrough(task.done).opacity(task.done ? 0.6 : 1)
                .lineLimit(1).help(task.title)
            Spacer(minLength: 0)
            if row.childCount > 0 {
                Text("\(row.finished)/\(row.childCount)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            }
            Button { addingChild = true; revised = ""; editing = task } label: {
                Image(systemName: "plus.circle").foregroundStyle(.black).font(.system(size: 12))
            }.help("Add subtask").accessibilityLabel("Add subtask to \(task.title)")
            Button { addingChild = false; revised = task.title; editing = task } label: { Image(systemName: "pencil") }.help("Edit")
            Button { deleting = task } label: { Image(systemName: "trash") }.help("Delete")
        }.buttonStyle(.plain).font(.system(size: 12))
        .padding(.leading, CGFloat(min(row.depth, 6)) * 14 + 5).padding(.trailing, 9)
        .frame(height: layout.pitch)
    }
}

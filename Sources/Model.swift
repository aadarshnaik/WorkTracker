import Foundation

struct ActionItem: Identifiable, Codable, Equatable {
    let id: UUID
    var title: String
    var done: Bool
    var parentID: UUID?

    init(_ title: String, parentID: UUID? = nil) {
        self.parentID = parentID
        id = UUID()
        self.title = title
        done = false
    }
}

struct TaskRow: Identifiable {
    let item: ActionItem
    let depth: Int
    let childCount: Int
    let finished: Int
    var id: UUID { item.id }
}

struct TaskTab: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var items: [ActionItem] = []

    var pending: [ActionItem] { items.filter { $0.parentID == nil && !$0.done } }
    var openSubitemCount: Int { items.filter { $0.parentID != nil && !$0.done }.count }
    var completed: [ActionItem] { items.filter { $0.parentID == nil && $0.done } }
    func checklist(collapsed: Set<UUID> = []) -> [TaskRow] { rows(items.filter { $0.parentID == nil }, collapsed: collapsed) }

    func rows(_ roots: [ActionItem], collapsed: Set<UUID> = []) -> [TaskRow] {
        let children = Dictionary(grouping: items, by: \.parentID)
        var result = [TaskRow]()
        func visit(_ item: ActionItem, depth: Int) {
            let nested = children[item.id] ?? []
            result.append(TaskRow(item: item, depth: depth, childCount: nested.count,
                                  finished: nested.filter(\.done).count))
            if !collapsed.contains(item.id) {
                for child in nested { visit(child, depth: depth + 1) }
            }
        }
        for root in roots { visit(root, depth: 0) }
        return result
    }

    mutating func add(_ title: String, under parent: UUID? = nil) {
        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        if let parent {
            guard items.contains(where: { $0.id == parent }) else { return }
            items.append(ActionItem(clean, parentID: parent))
            refresh(parent)
        } else { items.insert(ActionItem(clean), at: 0) }
    }

    private mutating func refresh(_ parent: UUID?) {
        var current = parent
        while let id = current, let index = items.firstIndex(where: { $0.id == id }) {
            let children = items.filter { $0.parentID == id }
            if !children.isEmpty { items[index].done = children.allSatisfy(\.done) }
            current = items[index].parentID
        }
    }

    mutating func toggle(_ item: ActionItem) {
        let ids = Set(rows([item]).map(\.id))
        for index in items.indices where ids.contains(items[index].id) { items[index].done = !item.done }
        refresh(item.parentID)
    }

    mutating func delete(_ item: ActionItem) {
        let ids = Set(rows([item]).map(\.id))
        items.removeAll { ids.contains($0.id) }
        refresh(item.parentID)
    }

}

struct Board: Codable, Equatable {
    private(set) var tabs: [TaskTab]
    private(set) var selectedID: UUID
    init() {
        let first = TaskTab(name: "Work items")
        tabs = [first]
        selectedID = first.id
    }

    private struct Legacy: Decodable {
        let items: [ActionItem]
    }

    init(from decoder: Decoder) throws {
        self.init()
        let data = try decoder.container(keyedBy: CodingKeys.self)
        if !data.contains(.tabs) {
            let old = try Legacy(from: decoder)
            tabs[0].items = old.items
            return
        }
        tabs = try data.decode([TaskTab].self, forKey: .tabs)
        selectedID = try data.decode(UUID.self, forKey: .selectedID)
        let ids = Set(tabs.map(\.id))
        guard ids.count == tabs.count, ids.contains(selectedID) else {
            throw DecodingError.dataCorruptedError(forKey: .tabs, in: data, debugDescription: "Invalid tab selection")
        }
    }

    private var index: Int { tabs.firstIndex { $0.id == selectedID }! }
    var current: TaskTab {
        get { tabs[index] }
        set { if newValue.id == selectedID { tabs[index] = newValue } }
    }
    mutating func select(_ id: UUID) {
        if tabs.contains(where: { $0.id == id }) { selectedID = id }
    }

    mutating func addTab(_ name: String) {
        let tab = TaskTab(name: name)
        tabs.append(tab)
        selectedID = tab.id
    }

    mutating func deleteCurrent() {
        guard tabs.count > 1 else { return }
        let old = index
        tabs.remove(at: old)
        selectedID = tabs[min(old, tabs.count - 1)].id
    }

    static func load(_ file: URL) throws -> Board {
        do { return try JSONDecoder().decode(Board.self, from: Data(contentsOf: file)) }
        catch let error as CocoaError where error.code == .fileReadNoSuchFile { return Board() }
    }

    func save(_ file: URL) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(self).write(to: file, options: .atomic)
    }
}

// Read down each column. Prefer wider columns when the display is tall enough.
struct ChecklistLayout {
    let columns: Int
    let perColumn: Int
    let pitch: CGFloat
    let bodyHeight: CGFloat
    var fontSize: CGFloat { pitch < 18 ? 12 : 13 }

    init(size: CGSize, count: Int) {
        bodyHeight = max(0, size.height)
        let capacity = max(1, Int(bodyHeight / 17))
        let limit = max(1, Int((size.width - 39) / 300))
        columns = min(limit, max(1, (count + capacity - 1) / capacity))
        perColumn = max(1, (count + columns - 1) / columns)
        pitch = min(22, max(17, floor(bodyHeight / CGFloat(perColumn))))
    }
}

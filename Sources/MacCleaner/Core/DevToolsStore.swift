import SwiftUI

@MainActor
final class DevToolsStore: ObservableObject {
    let items = Catalog.items

    /// item id → found paths with sizes (size -1 while measuring)
    @Published var sizes: [String: [PathSize]] = [:]
    @Published var scanning = false
    @Published var progressDone = 0
    @Published var progressTotal = 0
    @Published var lastScan: Date?

    /// Categories the user said they don't use. Everything in them is recommended for removal.
    @Published var unused: Set<ToolCategory> {
        didSet { UserDefaults.standard.set(unused.map(\.rawValue), forKey: "unusedCategories") }
    }

    init() {
        let saved = UserDefaults.standard.stringArray(forKey: "unusedCategories") ?? []
        unused = Set(saved.compactMap(ToolCategory.init(rawValue:)))
    }

    // MARK: Scanning

    func scan(only ids: Set<String>? = nil) async {
        let full = ids == nil
        if full {
            guard !scanning else { return }
            scanning = true
        }
        let targets = items.filter { ids?.contains($0.id) ?? true }
        let expanded: [(String, [String])] = await Task.detached(priority: .userInitiated) {
            targets.map { item in (item.id, Array(Set(item.paths.flatMap(Paths.expand))).sorted()) }
        }.value

        var owners: [String: [String]] = [:]
        for (id, paths) in expanded {
            sizes[id] = paths.map { PathSize(path: $0, size: -1) }
            for p in paths { owners[p, default: []].append(id) }
        }
        if full {
            progressTotal = owners.count
            progressDone = 0
        }

        await Measure.run(Array(owners.keys)) { path, size in
            for id in owners[path] ?? [] {
                if let i = self.sizes[id]?.firstIndex(where: { $0.path == path }) {
                    self.sizes[id]?[i].size = size
                }
            }
            if full { self.progressDone += 1 }
        }

        if full {
            scanning = false
            lastScan = .now
        }
    }

    func remove(paths: [String]) async {
        let fm = FileManager.default
        let gone = paths.filter { !fm.fileExists(atPath: $0) }
        guard !gone.isEmpty else { return }

        var toMeasure: [String: [String]] = [:]
        for id in Array(sizes.keys) {
            sizes[id]?.removeAll { ps in
                (gone.contains { ps.path == $0 || ps.path.hasPrefix($0 + "/") }) && !fm.fileExists(atPath: ps.path)
            }
            for ps in sizes[id] ?? [] where gone.contains(where: { $0.hasPrefix(ps.path + "/") }) {
                toMeasure[ps.path, default: []].append(id)
            }
        }

        guard !toMeasure.isEmpty else { return }
        await Measure.run(Array(toMeasure.keys)) { path, size in
            for id in toMeasure[path] ?? [] {
                if let i = self.sizes[id]?.firstIndex(where: { $0.path == path }) {
                    self.sizes[id]?[i].size = size
                }
            }
        }
    }

    // MARK: Queries

    func paths(_ item: CleanupItem) -> [PathSize] { sizes[item.id] ?? [] }
    func isFound(_ item: CleanupItem) -> Bool { !paths(item).isEmpty }
    func isMeasuring(_ item: CleanupItem) -> Bool { paths(item).contains { $0.size < 0 } }
    func total(_ item: CleanupItem) -> Int64 { Paths.uniqueTotal(paths(item)) }
    func displaySize(_ item: CleanupItem) -> Int64 { isMeasuring(item) ? -1 : total(item) }

    func total(of items: [CleanupItem]) -> Int64 { Paths.uniqueTotal(items.flatMap(paths)) }
    func total(ofIDs ids: Set<String>) -> Int64 { total(of: items.filter { ids.contains($0.id) }) }
    func categoryTotal(_ c: ToolCategory) -> Int64 { total(of: items.filter { $0.category == c }) }
    func safetyTotal(_ s: Safety) -> Int64 { total(of: items.filter { $0.safety == s }) }

    func isRecommended(_ item: CleanupItem) -> Bool {
        item.safety == .safe || unused.contains(item.category)
    }

    var recommendedTotal: Int64 { total(of: items.filter(isRecommended)) }

    func advice(for item: CleanupItem) -> Advice {
        if unused.contains(item.category) {
            let how = item.trashable ? "" : " (use the Terminal command)"
            return Advice(text: "Remove: you don't use \(item.category.title)\(how)", color: .green)
        }
        switch item.safety {
        case .safe: return Advice(text: "Recommended: safe to clean", color: .green)
        case .redownload: return Advice(text: "Delete if you're not using it right now", color: .blue)
        case .caution: return Advice(text: "Look inside before deleting", color: .orange)
        case .keep: return Advice(text: "Keep while you use \(item.category.title)", color: .secondary)
        }
    }

    /// Builds a Trash request for the given items (respecting each item's delete mode).
    func trashRequest(for selected: [CleanupItem]) -> TrashRequest? {
        var paths: [String] = []
        for item in selected where item.trashable {
            for ps in self.paths(item) where ps.size != 0 {
                if item.mode == .contents {
                    paths += FileOps.children(ps.path)
                } else {
                    paths.append(ps.path)
                }
            }
        }
        paths = Paths.removeNested(paths)
        guard !paths.isEmpty else { return nil }
        let title = selected.count == 1 ? "Move “\(selected[0].name)” to the Trash?" : "Move \(selected.count) items to the Trash?"
        return TrashRequest(title: title, names: selected.map(\.name), paths: paths,
                            bytes: total(of: selected), context: Set(selected.map(\.id)))
    }

    /// Item ids whose paths contain or are inside any of the given paths.
    func itemIDs(touching paths: [String]) -> Set<String> {
        var ids = Set<String>()
        for item in items {
            for ps in self.paths(item) {
                if paths.contains(where: { $0 == ps.path || $0.hasPrefix(ps.path + "/") || ps.path.hasPrefix($0 + "/") }) {
                    ids.insert(item.id)
                }
            }
        }
        return ids
    }
}

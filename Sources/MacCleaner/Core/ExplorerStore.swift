import SwiftUI

struct ExplorerEntry: Identifiable, Hashable, Sendable {
    var id: String { path }
    let path: String
    let name: String
    let isDirectory: Bool
    let isSymlink: Bool
    var size: Int64
}

@MainActor
final class ExplorerStore: ObservableObject {
    @Published private(set) var current: String = Paths.home
    @Published private(set) var entries: [ExplorerEntry] = []
    @Published private(set) var loading = false
    @Published private(set) var error: String?

    private var history: [String] = []
    private var cache: [String: Int64] = [:]
    private var task: Task<Void, Never>?
    private var loadedOnce = false

    var canGoBack: Bool { !history.isEmpty }
    var totalSize: Int64 { entries.reduce(0) { $0 + max($1.size, 0) } }
    var maxSize: Int64 { entries.map(\.size).max() ?? 0 }

    func loadIfNeeded() {
        if !loadedOnce { load() }
    }

    func go(to path: String) {
        guard path != current else { return }
        history.append(current)
        current = path
        load()
    }

    func goBack() {
        guard let p = history.popLast() else { return }
        current = p
        load()
    }

    func goUp() {
        let parent = (current as NSString).deletingLastPathComponent
        go(to: parent.isEmpty ? "/" : parent)
    }

    func reload(clearCache: Bool = true) {
        if clearCache { cache.removeAll() }
        load()
    }

    func remove(paths: [String]) {
        let fm = FileManager.default
        let gone = Set(paths.filter { !fm.fileExists(atPath: $0) })
        guard !gone.isEmpty else { return }
        entries.removeAll { gone.contains($0.path) }
        for p in gone {
            cache.removeValue(forKey: p)
            for key in cache.keys where p.hasPrefix(key + "/") {
                cache.removeValue(forKey: key)
            }
        }
    }

    private func load() {
        loadedOnce = true
        task?.cancel()
        let path = current
        error = nil
        let listed = Self.list(path)
        if listed == nil { error = "Can't read this folder. Grant Full Disk Access in System Settings › Privacy & Security." }
        entries = (listed ?? []).map { entry in
            var e = entry
            if e.isDirectory, let c = cache[e.path] { e.size = c }
            return e
        }
        let pending = entries.filter { $0.size < 0 }.map(\.path)
        loading = !pending.isEmpty
        task = Task {
            await Measure.run(pending, limit: 8) { p, s in
                guard !Task.isCancelled, self.current == path else { return }
                self.cache[p] = s
                if let i = self.entries.firstIndex(where: { $0.path == p }) { self.entries[i].size = s }
            }
            if !Task.isCancelled { self.loading = false }
        }
    }

    /// Lists a folder. Files get their size immediately; folders get -1 (to be measured).
    private static func list(_ path: String) -> [ExplorerEntry]? {
        let keys: [URLResourceKey] = [.isDirectoryKey, .isSymbolicLinkKey, .totalFileAllocatedSizeKey, .fileAllocatedSizeKey]
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: URL(fileURLWithPath: path), includingPropertiesForKeys: keys, options: []) else { return nil }
        return urls.map { url in
            let v = try? url.resourceValues(forKeys: Set(keys))
            let isLink = v?.isSymbolicLink ?? false
            let isDir = (v?.isDirectory ?? false) && !isLink
            let fileSize = Int64(v?.totalFileAllocatedSize ?? v?.fileAllocatedSize ?? 0)
            return ExplorerEntry(path: url.path, name: url.lastPathComponent, isDirectory: isDir,
                                 isSymlink: isLink, size: isDir ? -1 : fileSize)
        }
    }
}

import AppKit
import Darwin
import Foundation

enum Paths {
    static let home = FileManager.default.homeDirectoryForCurrentUser.path

    /// Expands `~` and glob patterns (including `{a,b}`) into existing paths.
    static func expand(_ pattern: String) -> [String] {
        let p = (pattern as NSString).expandingTildeInPath
        let fm = FileManager.default
        if !p.contains("*") && !p.contains("{") && !p.contains("?") {
            return fm.fileExists(atPath: p) ? [p] : []
        }
        var g = glob_t()
        defer { globfree(&g) }
        guard glob(p, GLOB_BRACE, nil, &g) == 0 else { return [] }
        var out: [String] = []
        for i in 0..<Int(g.gl_pathc) {
            if let c = g.gl_pathv[i] {
                let s = String(cString: c)
                if fm.fileExists(atPath: s) { out.append(s) }
            }
        }
        return out
    }

    /// Sum of sizes, ignoring duplicates and paths nested inside other listed paths.
    static func uniqueTotal<S: Sized>(_ items: [S]) -> Int64 {
        let sorted = items.filter { $0.size > 0 }.sorted { $0.path.count < $1.path.count }
        var kept: [String] = []
        var total: Int64 = 0
        for item in sorted {
            if kept.contains(where: { item.path == $0 || item.path.hasPrefix($0 + "/") }) { continue }
            kept.append(item.path)
            total += item.size
        }
        return total
    }

    static func removeNested(_ paths: [String]) -> [String] {
        var kept: [String] = []
        for p in Set(paths).sorted(by: { $0.count < $1.count })
        where !kept.contains(where: { p == $0 || p.hasPrefix($0 + "/") }) {
            kept.append(p)
        }
        return kept
    }

    static func pretty(_ path: String) -> String {
        if path == home { return "~" }
        if path.hasPrefix(home + "/") { return "~" + path.dropFirst(home.count) }
        return path
    }
}

enum Sizer {
    private struct Inode: Hashable {
        let dev: Int32
        let ino: UInt64
    }

    /// Space actually used on disk by a file or folder tree, measured off the main thread.
    static func measure(_ path: String) async -> Int64 {
        measureSync(path)
    }

    /// Walks the tree with fts. Doesn't follow symlinks inside the tree, doesn't cross into
    /// other volumes, and counts hard-linked files once.
    static func measureSync(_ path: String) -> Int64 {
        guard let cPath = strdup(path) else { return 0 }
        defer { free(cPath) }
        var argv: [UnsafeMutablePointer<CChar>?] = [cPath, nil]
        guard let fts = fts_open(&argv, FTS_PHYSICAL | FTS_COMFOLLOW | FTS_NOCHDIR | FTS_XDEV, nil) else {
            return 0
        }
        defer { fts_close(fts) }

        var total: Int64 = 0
        var seen = Set<Inode>()
        var counter = 0
        while let ent = fts_read(fts) {
            counter += 1
            if counter & 0xFFF == 0 && Task.isCancelled { break }
            let info = Int32(ent.pointee.fts_info)
            switch info {
            case FTS_F, FTS_SL, FTS_SLNONE, FTS_DEFAULT:
                guard let st = ent.pointee.fts_statp?.pointee else { continue }
                if info == FTS_F && st.st_nlink > 1 {
                    if !seen.insert(Inode(dev: st.st_dev, ino: st.st_ino)).inserted { continue }
                }
                total += Int64(st.st_blocks) * 512
            default:
                break
            }
        }
        return total
    }

    /// Sizes of the immediate children of a folder, largest first.
    static func children(of path: String) async -> [PathSize] {
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: path) else { return [] }
        let paths = names.map { (path as NSString).appendingPathComponent($0) }
        return await withTaskGroup(of: PathSize.self) { group in
            var results: [PathSize] = []
            var iterator = paths.makeIterator()
            for _ in 0..<8 {
                guard let p = iterator.next() else { break }
                group.addTask { PathSize(path: p, size: measureSync(p)) }
            }
            while let r = await group.next() {
                results.append(r)
                if let p = iterator.next() {
                    group.addTask { PathSize(path: p, size: measureSync(p)) }
                }
            }
            return results.sorted { $0.size > $1.size }
        }
    }
}

enum Measure {
    /// Measures paths concurrently (limited), reporting each result on the main actor as it completes.
    @MainActor
    static func run(_ paths: [String], limit: Int = 6, onResult: (String, Int64) -> Void) async {
        await withTaskGroup(of: (String, Int64).self) { group in
            var iterator = paths.makeIterator()
            for _ in 0..<limit {
                guard let p = iterator.next() else { break }
                group.addTask { (p, await Sizer.measure(p)) }
            }
            while let result = await group.next() {
                onResult(result.0, result.1)
                if let p = iterator.next() {
                    group.addTask { (p, await Sizer.measure(p)) }
                }
            }
        }
    }
}

enum FileOps {
    static func trash(_ paths: [String]) async -> [TrashFailure] {
        var failures: [TrashFailure] = []
        for p in paths {
            do {
                try FileManager.default.trashItem(at: URL(fileURLWithPath: p), resultingItemURL: nil)
            } catch {
                failures.append(TrashFailure(path: p, reason: error.localizedDescription))
            }
        }
        return failures
    }

    static func children(_ path: String) -> [String] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: path)) ?? []
        return names.map { (path as NSString).appendingPathComponent($0) }
    }

    static func shellQuote(_ s: String) -> String {
        "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    static func removalCommand(for paths: [String]) -> String {
        paths.map { p in
            let parent = (p as NSString).deletingLastPathComponent
            let sudo = FileManager.default.isWritableFile(atPath: parent) ? "" : "sudo "
            return sudo + "rm -rf " + shellQuote(p)
        }.joined(separator: "\n")
    }

    @MainActor static func reveal(_ path: String) {
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
    }

    @MainActor static func copy(_ s: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(s, forType: .string)
    }

    /// Returns an error message, or nil on success.
    @MainActor static func emptyTrash() -> String? {
        var err: NSDictionary?
        NSAppleScript(source: "tell application \"Finder\" to empty trash")?.executeAndReturnError(&err)
        if let err {
            return (err[NSAppleScript.errorMessage] as? String) ?? "Could not empty the Trash."
        }
        return nil
    }

    static func hasFullDiskAccess() -> Bool {
        let probe = Paths.home + "/Library/Application Support/com.apple.TCC/TCC.db"
        let fd = open(probe, O_RDONLY)
        if fd >= 0 { close(fd); return true }
        return false
    }

    @MainActor static func openFullDiskAccessSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
            NSWorkspace.shared.open(url)
        }
    }

    static func diskSpace() -> (total: Int64, free: Int64) {
        let url = URL(fileURLWithPath: Paths.home)
        let v = try? url.resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey])
        return (Int64(v?.volumeTotalCapacity ?? 0), v?.volumeAvailableCapacityForImportantUsage ?? 0)
    }
}

enum Fmt {
    static func size(_ bytes: Int64) -> String {
        bytes < 0 ? "…" : ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}

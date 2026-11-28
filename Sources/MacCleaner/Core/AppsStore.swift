import AppKit
import SwiftUI

struct RelatedPath: Identifiable, Hashable, Sendable, Sized {
    enum Kind: String, Sendable { case data = "Data & settings", cache = "Cache" }
    var id: String { path }
    let path: String
    let kind: Kind
    var size: Int64 = -1
}

struct AppInfo: Identifiable, Sendable {
    var id: String { appPath }
    let name: String
    let bundleID: String
    let appPath: String
    var appSize: Int64 = -1
    var related: [RelatedPath]

    var isMeasuring: Bool { appSize < 0 || related.contains { $0.size < 0 } }
    var cacheSize: Int64 { Paths.uniqueTotal(related.filter { $0.kind == .cache }) }
    var dataSize: Int64 { max(0, Paths.uniqueTotal(related) - cacheSize) }
    var total: Int64 { max(appSize, 0) + Paths.uniqueTotal(related) }
}

@MainActor
final class AppsStore: ObservableObject {
    @Published var apps: [AppInfo] = []
    @Published var scanning = false
    @Published var progressDone = 0
    @Published var progressTotal = 0

    func scan() async {
        guard !scanning else { return }
        scanning = true
        apps = await Task.detached(priority: .userInitiated) { AppDiscovery.discoverAll() }.value
        await measure(apps)
        scanning = false
    }

    func refresh(_ id: String) async {
        guard let idx = apps.firstIndex(where: { $0.id == id }) else { return }
        guard FileManager.default.fileExists(atPath: id),
              let fresh = await Task.detached(operation: { AppDiscovery.info(for: id) }).value else {
            apps.remove(at: idx)
            return
        }
        apps[idx] = fresh
        await measure([fresh], trackProgress: false)
    }

    func remove(paths: [String], appIDs: Set<String>) async {
        let fm = FileManager.default
        let gone = paths.filter { !fm.fileExists(atPath: $0) }
        guard !gone.isEmpty else { return }

        var toMeasure: Set<String> = []
        for id in appIDs {
            guard let idx = apps.firstIndex(where: { $0.id == id }) else { continue }
            if !fm.fileExists(atPath: apps[idx].appPath) {
                apps.remove(at: idx)
                continue
            }
            apps[idx].related.removeAll { r in
                (gone.contains { r.path == $0 || r.path.hasPrefix($0 + "/") }) && !fm.fileExists(atPath: r.path)
            }
            for r in apps[idx].related where gone.contains(where: { $0.hasPrefix(r.path + "/") }) {
                toMeasure.insert(r.path)
            }
            if gone.contains(where: { $0.hasPrefix(apps[idx].appPath + "/") }) {
                toMeasure.insert(apps[idx].appPath)
            }
        }

        guard !toMeasure.isEmpty else { return }
        await Measure.run(Array(toMeasure)) { path, size in
            for id in appIDs {
                guard let i = self.apps.firstIndex(where: { $0.id == id }) else { continue }
                if self.apps[i].appPath == path { self.apps[i].appSize = size }
                if let j = self.apps[i].related.firstIndex(where: { $0.path == path }) {
                    self.apps[i].related[j].size = size
                }
            }
        }
    }

    private func measure(_ list: [AppInfo], trackProgress: Bool = true) async {
        var owners: [String: [String]] = [:]
        for app in list {
            owners[app.appPath, default: []].append(app.id)
            for r in app.related { owners[r.path, default: []].append(app.id) }
        }
        if trackProgress { progressTotal = owners.count; progressDone = 0 }
        await Measure.run(Array(owners.keys)) { path, size in
            for id in owners[path] ?? [] {
                guard let i = self.apps.firstIndex(where: { $0.id == id }) else { continue }
                if self.apps[i].appPath == path { self.apps[i].appSize = size }
                if let j = self.apps[i].related.firstIndex(where: { $0.path == path }) {
                    self.apps[i].related[j].size = size
                }
            }
            if trackProgress { self.progressDone += 1 }
        }
    }
}

enum AppDiscovery {
    static func discoverAll() -> [AppInfo] {
        let patterns = ["/Applications/*.app", "/Applications/*/*.app", "~/Applications/*.app", "~/Applications/*/*.app"]
        var seen = Set<String>()
        var out: [AppInfo] = []
        for path in patterns.flatMap(Paths.expand) where seen.insert(path).inserted {
            if let info = info(for: path) { out.append(info) }
        }
        return out
    }

    /// Chromium/Electron apps keep caches inside Application Support.
    private static let embeddedCacheDirs = ["Cache", "Code Cache", "GPUCache", "CachedData", "DawnCache", "DawnGraphiteCache",
                                            "ShaderCache", "GrShaderCache", "Crashpad", "logs", "Service Worker/CacheStorage",
                                            "component_crx_cache", "CachedExtensionVSIXs"]

    static func info(for appPath: String) -> AppInfo? {
        guard let bundle = Bundle(path: appPath) else { return nil }
        let fileName = ((appPath as NSString).lastPathComponent as NSString).deletingPathExtension
        let bid = bundle.bundleIdentifier ?? ""
        let bundleName = bundle.object(forInfoDictionaryKey: "CFBundleName") as? String
        let display = (bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String) ?? fileName

        let L = Paths.home + "/Library"
        var candidates: [(String, RelatedPath.Kind)] = []
        if !bid.isEmpty {
            candidates += [
                ("\(L)/Application Support/\(bid)", .data),
                ("\(L)/Containers/\(bid)", .data),
                ("\(L)/Preferences/\(bid).plist", .data),
                ("\(L)/Caches/\(bid)", .cache),
                ("\(L)/HTTPStorages/\(bid)", .cache),
                ("\(L)/WebKit/\(bid)", .cache),
                ("\(L)/Logs/\(bid)", .cache),
                ("\(L)/Saved Application State/\(bid).savedState", .cache),
            ]
            for g in Paths.expand("\(L)/Group Containers/*.\(bid)") { candidates.append((g, .data)) }
        }
        let names = Set([fileName, bundleName].compactMap { $0 }.filter { $0.count >= 3 })
        for n in names {
            candidates += [
                ("\(L)/Application Support/\(n)", .data),
                ("\(L)/Caches/\(n)", .cache),
                ("\(L)/Logs/\(n)", .cache),
            ]
        }

        let fm = FileManager.default
        var related: [RelatedPath] = []
        var seen = Set<String>()
        for (p, kind) in candidates where fm.fileExists(atPath: p) && seen.insert(p).inserted {
            related.append(RelatedPath(path: p, kind: kind))
            if kind == .data, p.hasPrefix("\(L)/Application Support/") {
                for sub in embeddedCacheDirs {
                    let sp = p + "/" + sub
                    if fm.fileExists(atPath: sp), seen.insert(sp).inserted {
                        related.append(RelatedPath(path: sp, kind: .cache))
                    }
                }
            }
        }
        return AppInfo(name: display, bundleID: bid, appPath: appPath, related: related)
    }
}

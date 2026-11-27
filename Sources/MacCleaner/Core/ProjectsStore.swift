import SwiftUI

struct JunkFolder: Identifiable, Hashable, Sendable, Sized {
    var id: String { path }
    let path: String
    let project: String
    let kind: String
    let restore: String
    let safety: Safety
    var size: Int64 = -1
}

struct JunkRule: Sendable {
    let name: String
    /// At least one of these files must exist next to the folder (empty = always matches).
    var markers: [String] = []
    /// A file that must exist inside the folder.
    var requiresChild: String? = nil
    let kind: String
    let restore: String
    var safety: Safety = .safe
}

@MainActor
final class ProjectsStore: ObservableObject {
    @Published var root: String {
        didSet { UserDefaults.standard.set(root, forKey: "projectsRoot") }
    }
    @Published var folders: [JunkFolder] = []
    @Published var scanning = false
    @Published var status = ""
    @Published var hasScanned = false

    init() {
        root = UserDefaults.standard.string(forKey: "projectsRoot") ?? Paths.home + "/Documents"
    }

    func scan() async {
        guard !scanning else { return }
        scanning = true
        status = "Searching for build folders…"
        folders = []
        let r = root
        let found = await Task.detached(priority: .userInitiated) { JunkFinder.find(root: r) }.value
        folders = found
        status = "Measuring \(found.count) folders…"
        await Measure.run(found.map(\.path)) { path, size in
            if let i = self.folders.firstIndex(where: { $0.path == path }) { self.folders[i].size = size }
        }
        scanning = false
        hasScanned = true
        status = ""
    }

    func remove(paths: [String]) {
        let gone = Set(paths)
        folders.removeAll { gone.contains($0.path) && !FileManager.default.fileExists(atPath: $0.path) }
    }
}

enum JunkFinder {
    static let gradleMarkers = ["build.gradle", "build.gradle.kts", "settings.gradle", "settings.gradle.kts", "gradlew"]

    static let rules: [JunkRule] = [
        JunkRule(name: "node_modules", kind: "node_modules", restore: "`npm install` / `yarn` / `pnpm install`"),
        JunkRule(name: ".dart_tool", markers: ["pubspec.yaml"], kind: "Dart tool cache", restore: "`flutter pub get`"),
        JunkRule(name: "build", markers: ["pubspec.yaml"], kind: "Flutter build output", restore: "`flutter run` / `flutter build`"),
        JunkRule(name: "build", markers: ["build.gradle", "build.gradle.kts"], kind: "Gradle build output", restore: "`./gradlew build`"),
        JunkRule(name: ".gradle", markers: gradleMarkers, kind: "Gradle project cache", restore: "Next Gradle build"),
        JunkRule(name: ".cxx", markers: ["build.gradle", "build.gradle.kts"], kind: "Android native build cache", restore: "Next Gradle build"),
        JunkRule(name: ".kotlin", markers: gradleMarkers, kind: "Kotlin compiler cache", restore: "Next Gradle build"),
        JunkRule(name: "Pods", markers: ["Podfile"], kind: "CocoaPods", restore: "`pod install`"),
        JunkRule(name: ".symlinks", markers: ["Podfile"], kind: "Flutter iOS plugin links", restore: "`flutter pub get`"),
        JunkRule(name: ".build", markers: ["Package.swift"], kind: "SwiftPM build", restore: "`swift build`"),
        JunkRule(name: "DerivedData", kind: "Xcode DerivedData", restore: "Next Xcode build"),
        JunkRule(name: ".venv", requiresChild: "pyvenv.cfg", kind: "Python virtualenv",
                 restore: "`python3 -m venv .venv && .venv/bin/pip install -r requirements.txt`", safety: .caution),
        JunkRule(name: "venv", requiresChild: "pyvenv.cfg", kind: "Python virtualenv",
                 restore: "`python3 -m venv venv && venv/bin/pip install -r requirements.txt`", safety: .caution),
        JunkRule(name: "env", requiresChild: "pyvenv.cfg", kind: "Python virtualenv",
                 restore: "`python3 -m venv env && env/bin/pip install -r requirements.txt`", safety: .caution),
        JunkRule(name: "__pycache__", kind: "Python bytecode", restore: "Automatic"),
        JunkRule(name: ".pytest_cache", kind: "pytest cache", restore: "Automatic"),
        JunkRule(name: ".mypy_cache", kind: "mypy cache", restore: "Automatic"),
        JunkRule(name: ".ruff_cache", kind: "ruff cache", restore: "Automatic"),
        JunkRule(name: ".tox", kind: "tox environments", restore: "`tox`"),
        JunkRule(name: "target", markers: ["Cargo.toml"], kind: "Rust build output", restore: "`cargo build`"),
        JunkRule(name: "target", markers: ["pom.xml"], kind: "Maven build output", restore: "`mvn package`"),
        JunkRule(name: ".next", markers: ["package.json"], kind: "Next.js build", restore: "`npm run build` / `dev`"),
        JunkRule(name: ".nuxt", markers: ["package.json"], kind: "Nuxt build", restore: "`npm run build` / `dev`"),
        JunkRule(name: ".turbo", markers: ["package.json", "turbo.json"], kind: "Turborepo cache", restore: "Automatic"),
        JunkRule(name: ".parcel-cache", kind: "Parcel cache", restore: "Automatic"),
        JunkRule(name: ".angular", markers: ["angular.json"], kind: "Angular cache", restore: "Automatic"),
        JunkRule(name: ".svelte-kit", markers: ["package.json"], kind: "SvelteKit build", restore: "Automatic"),
        JunkRule(name: ".expo", markers: ["package.json", "app.json"], kind: "Expo cache", restore: "Automatic"),
    ]

    private static let skipNames: Set<String> = [".git", ".Trash", ".hg", ".svn", "Library", "Applications"]

    static func find(root: String) -> [JunkFolder] {
        let fm = FileManager.default
        let keys: [URLResourceKey] = [.isDirectoryKey, .isSymbolicLinkKey]
        guard let en = fm.enumerator(at: URL(fileURLWithPath: root), includingPropertiesForKeys: keys,
                                     options: [.skipsPackageDescendants], errorHandler: { _, _ in true }) else { return [] }
        var out: [JunkFolder] = []
        for case let url as URL in en {
            guard let v = try? url.resourceValues(forKeys: Set(keys)),
                  v.isDirectory == true, v.isSymbolicLink != true else { continue }
            let name = url.lastPathComponent
            let dir = url.path
            let parent = url.deletingLastPathComponent().path

            if let rule = rules.first(where: { rule in
                rule.name == name
                    && (rule.markers.isEmpty || rule.markers.contains { fm.fileExists(atPath: parent + "/" + $0) })
                    && (rule.requiresChild.map { fm.fileExists(atPath: dir + "/" + $0) } ?? true)
            }) {
                out.append(JunkFolder(path: dir, project: parent, kind: rule.kind, restore: rule.restore, safety: rule.safety))
                en.skipDescendants()
                continue
            }
            if skipNames.contains(name) || name.hasPrefix(".") {
                en.skipDescendants()
            }
        }
        return out
    }
}

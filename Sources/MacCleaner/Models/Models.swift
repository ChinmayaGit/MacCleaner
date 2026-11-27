import SwiftUI

/// How safe it is to delete something.
enum Safety: Int, CaseIterable, Identifiable, Comparable, Sendable {
    case safe, redownload, caution, keep

    var id: Int { rawValue }
    static func < (l: Safety, r: Safety) -> Bool { l.rawValue < r.rawValue }

    var title: String {
        switch self {
        case .safe: "Safe to delete"
        case .redownload: "Re-downloadable"
        case .caution: "Review first"
        case .keep: "Keep"
        }
    }

    var symbol: String {
        switch self {
        case .safe: "checkmark.seal.fill"
        case .redownload: "arrow.down.circle.fill"
        case .caution: "exclamationmark.triangle.fill"
        case .keep: "lock.fill"
        }
    }

    var color: Color {
        switch self {
        case .safe: .green
        case .redownload: .blue
        case .caution: .orange
        case .keep: .gray
        }
    }

    var explanation: String {
        switch self {
        case .safe:
            "Pure cache or build output. The tool recreates it automatically when needed. The only cost is a slower first build or launch."
        case .redownload:
            "Not your own data, just big downloads. Delete it if you aren't using it right now and download it again when you need it."
        case .caution:
            "May contain your own data, settings or environments. Look inside (use Breakdown) and decide what to remove."
        case .keep:
            "Needed by tools you use. If you no longer use the tool, uninstall it with the command shown instead of deleting files."
        }
    }
}

/// How an item should be removed.
enum DeleteMode: Sendable {
    /// Move the folder itself to the Trash.
    case folder
    /// Move the folder's contents to the Trash but keep the (empty) folder.
    case contents
    /// Don't trash from the app; the user should run the shown Terminal command.
    case commandOnly
}

enum ToolCategory: String, CaseIterable, Identifiable, Codable, Sendable {
    case android, gradle, java, flutter, xcode, python, ml, node, homebrew, docker, rust, go, editors, system

    var id: String { rawValue }

    var title: String {
        switch self {
        case .android: "Android"
        case .gradle: "Gradle & Maven"
        case .java: "Java (JDKs)"
        case .flutter: "Flutter & Dart"
        case .xcode: "Xcode & iOS"
        case .python: "Python"
        case .ml: "AI / ML models"
        case .node: "Node.js & JavaScript"
        case .homebrew: "Homebrew"
        case .docker: "Docker & containers"
        case .rust: "Rust"
        case .go: "Go"
        case .editors: "Editors & IDEs"
        case .system: "macOS & general"
        }
    }

    var symbol: String {
        switch self {
        case .android: "candybarphone"
        case .gradle: "hammer.fill"
        case .java: "cup.and.saucer.fill"
        case .flutter: "bird.fill"
        case .xcode: "swift"
        case .python: "chevron.left.forwardslash.chevron.right"
        case .ml: "brain"
        case .node: "shippingbox.fill"
        case .homebrew: "mug.fill"
        case .docker: "cube.fill"
        case .rust: "gearshape.2.fill"
        case .go: "hare.fill"
        case .editors: "curlybraces"
        case .system: "internaldrive.fill"
        }
    }

    var usedFor: String {
        switch self {
        case .android: "Building/running Android apps (native, Flutter or React Native)"
        case .gradle: "Android & Java/Kotlin builds (also Flutter's Android side)"
        case .java: "Gradle, Android builds, Java/Kotlin development"
        case .flutter: "Flutter & Dart development"
        case .xcode: "iOS/macOS apps, including Flutter iOS/macOS builds"
        case .python: "Python scripts, virtual envs and packages"
        case .ml: "Local AI/ML models (Hugging Face, Ollama…)"
        case .node: "JavaScript/TypeScript tools and web projects"
        case .homebrew: "Command line tools installed with brew"
        case .docker: "Containers and images"
        case .rust: "Rust development"
        case .go: "Go development"
        case .editors: "VS Code, Cursor, JetBrains IDEs"
        case .system: "macOS and general user files"
        }
    }
}

struct CleanupItem: Identifiable, Sendable {
    let id: String
    let name: String
    let category: ToolCategory
    let safety: Safety
    /// Paths with `~` and glob patterns (`*`, `{a,b}`).
    let paths: [String]
    let what: String
    let neededBy: String
    let restore: String
    var command: String? = nil
    var mode: DeleteMode = .folder
    var needsAdmin: Bool = false

    var trashable: Bool { mode != .commandOnly }

    /// A Terminal command to clean this item, if any.
    func commandText(for foundPaths: [String]) -> String? {
        if let command { return command }
        guard mode == .commandOnly, !foundPaths.isEmpty else { return nil }
        return foundPaths.map { (needsAdmin ? "sudo " : "") + "rm -rf " + FileOps.shellQuote($0) }
            .joined(separator: "\n")
    }
}

protocol Sized {
    var path: String { get }
    var size: Int64 { get }
}

/// A path on disk with its measured size. `size < 0` means "still measuring".
struct PathSize: Identifiable, Hashable, Sendable, Sized {
    var id: String { path }
    let path: String
    var size: Int64
    var name: String { (path as NSString).lastPathComponent }
}

struct Advice {
    let text: String
    let color: Color
}

struct TrashRequest: Identifiable {
    let id = UUID()
    let title: String
    let names: [String]
    let paths: [String]
    let bytes: Int64
    var context: Set<String> = []
}

struct TrashFailure: Identifiable, Sendable {
    var id: String { path }
    let path: String
    let reason: String
}

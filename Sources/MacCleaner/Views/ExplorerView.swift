import AppKit
import SwiftUI

struct ExplorerView: View {
    @EnvironmentObject var store: ExplorerStore
    @State private var selection: Set<String> = []
    @State private var trashRequest: TrashRequest?

    private var sorted: [ExplorerEntry] {
        store.entries.sorted { $0.size == $1.size ? $0.name < $1.name : $0.size > $1.size }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Button { store.goBack() } label: { Image(systemName: "chevron.left") }
                    .disabled(!store.canGoBack).help("Back")
                Button { store.goUp() } label: { Image(systemName: "arrow.up") }
                    .disabled(store.current == "/").help("Enclosing folder")
                Text(Paths.pretty(store.current))
                    .font(.headline).lineLimit(1).truncationMode(.head)
                Spacer()
                if store.loading { ProgressView().controlSize(.small) }
                Text("\(store.entries.count) items · \(Fmt.size(store.totalSize))").monospacedDigit().foregroundStyle(.secondary)
                Menu("Go to") {
                    Button("Home") { store.go(to: Paths.home) }
                    Button("Library") { store.go(to: Paths.home + "/Library") }
                    Button("Caches") { store.go(to: Paths.home + "/Library/Caches") }
                    Button("Application Support") { store.go(to: Paths.home + "/Library/Application Support") }
                    Button("Developer (Xcode & Simulators)") { store.go(to: Paths.home + "/Library/Developer") }
                    Button("Hidden ~/.cache") { store.go(to: Paths.home + "/.cache") }
                    Divider()
                    Button("Whole disk ( / )") { store.go(to: "/") }
                    Button("Choose Folder…", action: choose)
                }
                .fixedSize()
                Button { store.reload() } label: { Image(systemName: "arrow.clockwise") }.help("Re-measure")
            }
            .padding(10)
            Divider()

            if let err = store.error {
                ContentUnavailableView {
                    Label("No access", systemImage: "lock")
                } description: { Text(err) } actions: {
                    Button("Open Privacy Settings") { FileOps.openFullDiskAccessSettings() }
                }
            } else {
                List(selection: $selection) {
                    ForEach(sorted) { e in
                        ExplorerRow(entry: e, maxSize: store.maxSize).tag(e.path)
                    }
                }
                .contextMenu(forSelectionType: String.self) { ids in
                    Button("Show in Finder") { if let id = ids.first { FileOps.reveal(id) } }
                    Button("Copy Path") { FileOps.copy(ids.joined(separator: "\n")) }
                    Divider()
                    Button("Move to Trash…", role: .destructive) { requestTrash(ids) }
                } primaryAction: { ids in
                    if ids.count == 1, let id = ids.first, let e = store.entries.first(where: { $0.path == id }), e.isDirectory {
                        selection = []
                        store.go(to: id)
                    }
                }
            }
            Divider()
            HStack {
                Text("Double-click a folder to open it. Sizes are the real space used on disk, including hidden files.")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button(role: .destructive) { requestTrash(selection) } label: { Label("Move to Trash", systemImage: "trash") }
                    .disabled(selection.isEmpty)
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(.bar)
        }
        .navigationTitle("Disk Explorer")
        .onAppear { store.loadIfNeeded() }
        .trashConfirmation($trashRequest) { req in
            selection = []
            store.remove(paths: req.paths)
        }
    }

    private func requestTrash(_ ids: Set<String>) {
        let chosen = store.entries.filter { ids.contains($0.path) }
        guard !chosen.isEmpty else { return }
        trashRequest = TrashRequest(
            title: chosen.count == 1 ? "Move “\(chosen[0].name)” to the Trash?" : "Move \(chosen.count) items to the Trash?",
            names: chosen.map(\.name), paths: chosen.map(\.path),
            bytes: chosen.reduce(0) { $0 + max($1.size, 0) })
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.directoryURL = URL(fileURLWithPath: store.current)
        if panel.runModal() == .OK, let url = panel.url { store.go(to: url.path) }
    }
}

struct ExplorerRow: View {
    let entry: ExplorerEntry
    let maxSize: Int64

    var body: some View {
        HStack(spacing: 8) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: entry.path))
                .resizable().frame(width: 18, height: 18)
            Text(entry.name).lineLimit(1).truncationMode(.middle)
            if entry.isSymlink {
                Image(systemName: "arrowshape.turn.up.right").font(.caption).foregroundStyle(.secondary).help("Symbolic link")
            }
            Spacer(minLength: 12)
            ProgressView(value: Double(max(entry.size, 0)), total: Double(max(maxSize, 1)))
                .progressViewStyle(.linear)
                .frame(width: 160)
            SizeLabel(bytes: entry.size).frame(width: 84, alignment: .trailing)
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .opacity(entry.isDirectory ? 1 : 0)
        }
        .padding(.vertical, 1)
    }
}

import AppKit
import SwiftUI

struct ProjectsView: View {
    @EnvironmentObject var store: ProjectsStore
    @State private var checked: Set<String> = []
    @State private var trashRequest: TrashRequest?

    private struct ProjectGroup: Identifiable {
        var id: String { project }
        let project: String
        let total: Int64
        let folders: [JunkFolder]
    }

    private var groups: [ProjectGroup] {
        Dictionary(grouping: store.folders, by: \.project)
            .map { ProjectGroup(project: $0.key, total: Paths.uniqueTotal($0.value), folders: $0.value.sorted { $0.size > $1.size }) }
            .sorted { $0.total > $1.total }
    }

    private var kindTotals: [(kind: String, size: Int64)] {
        Dictionary(grouping: store.folders, by: \.kind)
            .map { (kind: $0.key, size: Paths.uniqueTotal($0.value)) }
            .sorted { $0.size > $1.size }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "folder")
                Text(Paths.pretty(store.root)).font(.headline).lineLimit(1).truncationMode(.head)
                Button("Choose Folder…", action: choose)
                Spacer()
                if store.scanning {
                    ProgressView().controlSize(.small)
                    Text(store.status).font(.caption).foregroundStyle(.secondary)
                }
                Button { Task { await store.scan() } } label: { Label("Scan", systemImage: "magnifyingglass") }
                    .buttonStyle(.borderedProminent)
                    .disabled(store.scanning)
            }
            .padding(12)

            if !kindTotals.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(kindTotals, id: \.kind) { k in
                            HStack(spacing: 6) {
                                Text(k.kind)
                                Text(Fmt.size(k.size)).fontWeight(.semibold).monospacedDigit()
                            }
                            .font(.callout)
                            .padding(.horizontal, 10).padding(.vertical, 5)
                            .background(.quaternary.opacity(0.6), in: Capsule())
                        }
                    }
                    .padding(.horizontal, 12)
                }
                .padding(.bottom, 10)
            }
            Divider()

            if store.folders.isEmpty {
                ContentUnavailableView {
                    Label(store.hasScanned ? "No build folders found" : "Find project build junk", systemImage: "folder.badge.gearshape")
                } description: {
                    Text("Pick the folder where you keep your code. MacCleaner finds `node_modules`, Flutter `build` and `.dart_tool`, `Pods`, Gradle `.gradle`/`build`, Python `venv`, Rust `target` and more. All of them can be recreated with one command.")
                } actions: {
                    Button("Scan \(Paths.pretty(store.root))") { Task { await store.scan() } }.disabled(store.scanning)
                }
            } else {
                list
            }
            Divider()
            footer
        }
        .navigationTitle("Project Junk")
        .trashConfirmation($trashRequest) { req in
            checked.subtract(req.paths)
            store.remove(paths: req.paths)
        }
    }

    private var list: some View {
        List {
            ForEach(groups) { group in
                Section {
                    ForEach(group.folders) { f in
                        HStack(spacing: 10) {
                            Toggle("", isOn: Binding(
                                get: { checked.contains(f.path) },
                                set: { on in if on { checked.insert(f.path) } else { checked.remove(f.path) } }
                            ))
                            .toggleStyle(.checkbox).labelsHidden()
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text((f.path as NSString).lastPathComponent).fontWeight(.medium)
                                    Text(f.kind).font(.caption).foregroundStyle(.secondary)
                                }
                                Text(LocalizedStringKey("Get it back: " + f.restore)).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            SafetyBadge(safety: f.safety)
                            SizeLabel(bytes: f.size).frame(width: 80, alignment: .trailing)
                            Button { FileOps.reveal(f.path) } label: { Image(systemName: "magnifyingglass") }
                                .buttonStyle(.borderless)
                        }
                        .padding(.vertical, 2)
                    }
                } header: {
                    HStack {
                        Text(Paths.pretty(group.project)).lineLimit(1).truncationMode(.head)
                        Spacer()
                        Text(Fmt.size(group.total)).monospacedDigit()
                    }
                    .font(.headline)
                }
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 10) {
            Button("Select All Safe") {
                checked = Set(store.folders.filter { $0.safety == .safe && $0.size > 0 }.map(\.path))
            }
            .disabled(store.folders.isEmpty)
            Button("Clear") { checked = [] }.disabled(checked.isEmpty)
            Spacer()
            let selected = store.folders.filter { checked.contains($0.path) }
            Text("\(selected.count) selected · \(Fmt.size(Paths.uniqueTotal(selected)))")
                .monospacedDigit().foregroundStyle(.secondary)
            Button(role: .destructive) {
                let paths = Paths.removeNested(selected.map(\.path))
                trashRequest = TrashRequest(
                    title: "Move \(paths.count) build folders to the Trash?",
                    names: paths.map(Paths.pretty), paths: paths, bytes: Paths.uniqueTotal(selected))
            } label: { Label("Move to Trash", systemImage: "trash") }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .disabled(checked.isEmpty)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.bar)
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.directoryURL = URL(fileURLWithPath: store.root)
        panel.prompt = "Choose"
        if panel.runModal() == .OK, let url = panel.url {
            store.root = url.path
            checked = []
            Task { await store.scan() }
        }
    }
}

import SwiftUI

struct DevToolsView: View {
    @EnvironmentObject var store: DevToolsStore
    @State private var safetyFilter: Safety?
    @State private var showMissing = false
    @State private var search = ""
    @State private var selectedID: String?
    @State private var checked: Set<String> = []
    @State private var trashRequest: TrashRequest?

    private struct CategoryGroup: Identifiable {
        var id: ToolCategory { category }
        let category: ToolCategory
        let total: Int64
        let items: [CleanupItem]
    }

    private var groups: [CategoryGroup] {
        let filtered = store.items.filter { item in
            (showMissing || store.isFound(item))
                && (safetyFilter == nil || item.safety == safetyFilter)
                && (search.isEmpty
                    || item.name.localizedCaseInsensitiveContains(search)
                    || item.what.localizedCaseInsensitiveContains(search)
                    || item.category.title.localizedCaseInsensitiveContains(search))
        }
        let sizes = Dictionary(uniqueKeysWithValues: filtered.map { ($0.id, store.total($0)) })
        return Dictionary(grouping: filtered, by: \.category)
            .map { cat, items in
                CategoryGroup(category: cat, total: store.categoryTotal(cat),
                      items: items.sorted { (sizes[$0.id] ?? 0) > (sizes[$1.id] ?? 0) })
            }
            .sorted { $0.total > $1.total }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            HSplitView {
                list.frame(minWidth: 480, idealWidth: 560)
                detail.frame(minWidth: 380, maxWidth: .infinity, maxHeight: .infinity)
            }
            Divider()
            footer
        }
        .navigationTitle("Developer Tools")
        .searchable(text: $search, prompt: "Search tools, e.g. gradle, emulator, pip")
        .toolbar {
            ToolbarItem {
                Button { Task { await store.scan() } } label: { Label("Rescan", systemImage: "arrow.clockwise") }
                    .disabled(store.scanning)
            }
        }
        .trashConfirmation($trashRequest) { req in
            checked.subtract(req.context)
            let ids = req.context.union(store.itemIDs(touching: req.paths))
            Task { await store.scan(only: ids) }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Picker("Show", selection: $safetyFilter) {
                Text("All").tag(Safety?.none)
                ForEach(Safety.allCases) { s in Text(s.title).tag(Safety?.some(s)) }
            }
            .pickerStyle(.segmented)
            .frame(maxWidth: 520)
            Toggle("Show not installed", isOn: $showMissing).toggleStyle(.checkbox)
            Spacer()
            if store.scanning {
                ProgressView(value: Double(store.progressDone), total: Double(max(store.progressTotal, 1)))
                    .frame(width: 120)
                Text("Scanning \(store.progressDone)/\(store.progressTotal)").font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var list: some View {
        List(selection: $selectedID) {
            ForEach(groups) { group in
                Section {
                    ForEach(group.items) { item in
                        DevItemRow(
                            item: item,
                            size: store.displaySize(item),
                            found: store.isFound(item),
                            advice: store.advice(for: item),
                            checked: Binding(
                                get: { checked.contains(item.id) },
                                set: { on in if on { checked.insert(item.id) } else { checked.remove(item.id) } }
                            )
                        )
                        .tag(item.id as String?)
                    }
                } header: {
                    HStack {
                        Label(group.category.title, systemImage: group.category.symbol)
                        Spacer()
                        Text(Fmt.size(group.total)).monospacedDigit()
                    }
                    .font(.headline)
                }
            }
        }
        .overlay {
            if groups.isEmpty && !store.scanning {
                ContentUnavailableView("Nothing here", systemImage: "sparkles",
                                       description: Text("No matching items were found on this Mac."))
            }
        }
    }

    @ViewBuilder private var detail: some View {
        if let id = selectedID, let item = store.items.first(where: { $0.id == id }) {
            DevItemDetail(item: item) { trashRequest = $0 }
        } else {
            ContentUnavailableView {
                Label("Select an item", systemImage: "info.circle")
            } description: {
                Text("See what it is, which tools need it, and how to get it back if you delete it.")
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 10) {
            Button("Select Recommended") {
                checked = Set(store.items.filter {
                    store.isRecommended($0) && $0.trashable && store.total($0) > 0
                }.map(\.id))
            }
            .help("Selects safe caches plus everything in categories you marked as \"don't use\" (Overview).")
            Button("Clear") { checked = [] }.disabled(checked.isEmpty)
            Spacer()
            Text("\(checked.count) selected · \(Fmt.size(store.total(ofIDs: checked)))")
                .monospacedDigit()
                .foregroundStyle(.secondary)
            Button(role: .destructive) {
                trashRequest = store.trashRequest(for: store.items.filter { checked.contains($0.id) })
            } label: {
                Label("Move to Trash", systemImage: "trash")
            }
            .buttonStyle(.borderedProminent)
            .tint(.red)
            .disabled(checked.isEmpty)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.bar)
    }
}

struct DevItemRow: View {
    let item: CleanupItem
    let size: Int64
    let found: Bool
    let advice: Advice
    @Binding var checked: Bool

    var body: some View {
        HStack(spacing: 10) {
            Toggle("", isOn: $checked)
                .toggleStyle(.checkbox)
                .labelsHidden()
                .disabled(!item.trashable || !found || size <= 0)
                .help(item.trashable ? "Select to move to Trash" : "Remove this with the Terminal command shown in details")
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name).fontWeight(.medium)
                Text(advice.text).font(.caption).foregroundStyle(advice.color)
            }
            Spacer(minLength: 6)
            SafetyBadge(safety: item.safety)
            Group {
                if found {
                    SizeLabel(bytes: size)
                } else {
                    Text("Not found").foregroundStyle(.tertiary)
                }
            }
            .frame(width: 84, alignment: .trailing)
        }
        .padding(.vertical, 3)
        .opacity(found ? 1 : 0.55)
    }
}

struct DevItemDetail: View {
    @EnvironmentObject var store: DevToolsStore
    let item: CleanupItem
    let onTrash: (TrashRequest) -> Void
    @State private var breakdownPath: String?

    var body: some View {
        let paths = store.paths(item)
        let advice = store.advice(for: item)
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: item.category.symbol)
                        .font(.system(size: 26))
                        .foregroundStyle(.tint)
                        .frame(width: 40)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.name).font(.title2.bold())
                        Text(item.category.title).foregroundStyle(.secondary)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(Fmt.size(store.displaySize(item))).font(.title2.bold()).monospacedDigit()
                        Text("used on disk").font(.caption).foregroundStyle(.secondary)
                    }
                }

                HStack(spacing: 10) {
                    SafetyBadge(safety: item.safety)
                    Text(advice.text).font(.callout.weight(.medium)).foregroundStyle(advice.color)
                }
                Text(item.safety.explanation).font(.callout).foregroundStyle(.secondary)

                Divider()
                InfoBlock(title: "What is it?", text: item.what)
                InfoBlock(title: "Who needs it?", text: item.neededBy)
                InfoBlock(title: "If you delete it: how to get it back", text: item.restore)

                if let cmd = item.commandText(for: paths.map(\.path)) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(item.trashable ? "Or clean it from Terminal" : "Remove it from Terminal").font(.headline)
                        if !item.trashable {
                            Text(item.needsAdmin
                                 ? "This location belongs to the system and needs your admin password, so the app doesn't delete it for you."
                                 : "This should be cleaned by its own tool so nothing breaks.")
                                .font(.callout).foregroundStyle(.secondary)
                        }
                        CommandBlock(command: cmd)
                    }
                }

                Divider()
                Text("Locations on this Mac").font(.headline)
                if paths.isEmpty {
                    Text("Not found on this Mac.").foregroundStyle(.secondary)
                }
                ForEach(paths) { ps in
                    PathRow(
                        path: ps.path, size: ps.size,
                        canTrash: item.trashable,
                        onTrash: { onTrash(singleRequest(ps)) },
                        onBreakdown: isDirectory(ps.path) ? { breakdownPath = ps.path } : nil
                    )
                }
                if let bp = breakdownPath {
                    BreakdownView(
                        path: bp,
                        canTrash: item.trashable,
                        onTrash: { e in onTrash(singleRequest(e)) },
                        onClose: { breakdownPath = nil }
                    )
                }
            }
            .padding(20)
        }
        .onChange(of: item.id) { breakdownPath = nil }
    }

    private func isDirectory(_ path: String) -> Bool {
        var isDir: ObjCBool = false
        return FileManager.default.fileExists(atPath: path, isDirectory: &isDir) && isDir.boolValue
    }

    private func singleRequest(_ ps: PathSize) -> TrashRequest {
        TrashRequest(title: "Move “\(ps.name)” to the Trash?", names: [Paths.pretty(ps.path)],
                     paths: [ps.path], bytes: max(ps.size, 0), context: [item.id])
    }
}

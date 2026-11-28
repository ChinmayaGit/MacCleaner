import AppKit
import SwiftUI

struct AppsView: View {
    @EnvironmentObject var store: AppsStore
    @State private var sortOrder = [KeyPathComparator(\AppInfo.total, order: .reverse)]
    @State private var selection: AppInfo.ID?
    @State private var search = ""
    @State private var trashRequest: TrashRequest?

    private var rows: [AppInfo] {
        store.apps
            .filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) || $0.bundleID.localizedCaseInsensitiveContains(search) }
            .sorted(using: sortOrder)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Each app's own size, plus the data and caches it keeps in your Library folder.")
                    .foregroundStyle(.secondary)
                Spacer()
                if store.scanning {
                    ProgressView(value: Double(store.progressDone), total: Double(max(store.progressTotal, 1)))
                        .frame(width: 120)
                }
                Text("\(store.apps.count) apps · \(Fmt.size(store.apps.reduce(0) { $0 + $1.total }))")
                    .monospacedDigit()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            Divider()
            HSplitView {
                table.frame(minWidth: 560)
                detail.frame(minWidth: 360, maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .navigationTitle("Applications")
        .searchable(text: $search, prompt: "Search apps")
        .toolbar {
            ToolbarItem {
                Button { Task { await store.scan() } } label: { Label("Rescan", systemImage: "arrow.clockwise") }
                    .disabled(store.scanning)
            }
        }
        .task { if store.apps.isEmpty { await store.scan() } }
        .trashConfirmation($trashRequest) { req in
            Task { await store.remove(paths: req.paths, appIDs: req.context) }
        }
    }

    private var table: some View {
        Table(rows, selection: $selection, sortOrder: $sortOrder) {
            TableColumn("Application", value: \.name) { app in
                HStack(spacing: 8) {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: app.appPath))
                        .resizable().frame(width: 20, height: 20)
                    Text(app.name).lineLimit(1)
                }
            }
            .width(min: 180, ideal: 240)
            TableColumn("App", value: \.appSize) { app in SizeLabel(bytes: app.appSize) }
                .width(min: 70, ideal: 85)
            TableColumn("Data", value: \.dataSize) { app in SizeLabel(bytes: app.isMeasuring ? -1 : app.dataSize) }
                .width(min: 70, ideal: 85)
            TableColumn("Cache", value: \.cacheSize) { app in SizeLabel(bytes: app.isMeasuring ? -1 : app.cacheSize) }
                .width(min: 70, ideal: 85)
            TableColumn("Total", value: \.total) { app in
                SizeLabel(bytes: app.isMeasuring ? -1 : app.total).fontWeight(.semibold)
            }
            .width(min: 70, ideal: 90)
        }
    }

    @ViewBuilder private var detail: some View {
        if let id = selection, let app = store.apps.first(where: { $0.id == id }) {
            AppDetail(app: app) { trashRequest = $0 }
        } else {
            ContentUnavailableView {
                Label("Select an app", systemImage: "square.grid.2x2")
            } description: {
                Text("See where its data and caches live, clear its caches, or uninstall it completely.")
            }
        }
    }
}

struct AppDetail: View {
    let app: AppInfo
    let onTrash: (TrashRequest) -> Void

    private var running: Bool {
        !app.bundleID.isEmpty && !NSRunningApplication.runningApplications(withBundleIdentifier: app.bundleID).isEmpty
    }

    private var isApple: Bool { app.bundleID.hasPrefix("com.apple.") && !app.bundleID.hasPrefix("com.apple.dt.") }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: app.appPath))
                        .resizable().frame(width: 56, height: 56)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(app.name).font(.title2.bold())
                        Text(app.bundleID).font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
                    }
                    Spacer()
                    SizeLabel(bytes: app.isMeasuring ? -1 : app.total).font(.title2.bold())
                }

                Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
                    GridRow { Text("Application"); SizeLabel(bytes: app.appSize) }
                    GridRow { Text("Data & settings"); SizeLabel(bytes: app.isMeasuring ? -1 : app.dataSize) }
                    GridRow { Text("Caches"); SizeLabel(bytes: app.isMeasuring ? -1 : app.cacheSize) }
                }

                if running {
                    Label("\(app.name) is running. Quit it before clearing caches or uninstalling.",
                          systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }

                HStack {
                    Button {
                        let paths = Paths.removeNested(app.related.filter { $0.kind == .cache }.map(\.path))
                        onTrash(TrashRequest(title: "Clear caches of \(app.name)?", names: paths.map(Paths.pretty),
                                             paths: paths, bytes: app.cacheSize, context: [app.id]))
                    } label: { Label("Clear Caches", systemImage: "sparkles") }
                        .disabled(app.cacheSize <= 0)

                    Button(role: .destructive) {
                        let paths = Paths.removeNested([app.appPath] + app.related.map(\.path))
                        onTrash(TrashRequest(title: "Uninstall \(app.name)?", names: paths.map(Paths.pretty),
                                             paths: paths, bytes: app.total, context: [app.id]))
                    } label: { Label("Uninstall…", systemImage: "trash") }
                        .disabled(isApple)
                }

                Text("**Caches** are safe to remove; the app rebuilds them (you may need to sign in to some websites again). **Data & settings** hold preferences, logins, documents and history. **Uninstall** moves the app and all its files listed below to the Trash.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Divider()
                Text("Files").font(.headline)
                PathRow(path: app.appPath, size: app.appSize, label: "Application", canTrash: false)
                ForEach(app.related) { r in
                    PathRow(path: r.path, size: r.size, label: r.kind.rawValue, onTrash: {
                        onTrash(TrashRequest(title: "Move “\((r.path as NSString).lastPathComponent)” to the Trash?",
                                             names: [Paths.pretty(r.path)], paths: [r.path],
                                             bytes: max(r.size, 0), context: [app.id]))
                    })
                }
                if app.related.isEmpty {
                    Text("No data or cache folders found (if this is a sandboxed app, grant Full Disk Access to see its container).")
                        .font(.callout).foregroundStyle(.secondary)
                }
            }
            .padding(20)
        }
    }
}

import Charts
import SwiftUI

struct OverviewView: View {
    @EnvironmentObject var dev: DevToolsStore
    @Binding var selection: SidebarItem?
    @State private var disk = FileOps.diskSpace()
    @State private var hasFDA = FileOps.hasFullDiskAccess()
    @State private var trashSize: Int64 = -1
    @State private var trashMessage: String?

    private struct CategoryStat: Identifiable {
        var id: ToolCategory { category }
        let category: ToolCategory
        let bytes: Int64
    }

    private var stats: [CategoryStat] {
        ToolCategory.allCases
            .map { CategoryStat(category: $0, bytes: dev.categoryTotal($0)) }
            .filter { $0.bytes > 0 }
            .sorted { $0.bytes > $1.bytes }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Storage Overview").font(.largeTitle.bold())
                    Text("Find out what's eating your disk, what it's for, and what's safe to remove.")
                        .foregroundStyle(.secondary)
                }

                if !hasFDA { fdaBanner }
                diskCard
                statCards
                chartCard
                profileCard
                flutterGuide
                trashCard
            }
            .padding(24)
            .frame(maxWidth: 1000, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle("Overview")
        .toolbar {
            ToolbarItem {
                Button {
                    Task { await refreshAll() }
                } label: { Label("Rescan", systemImage: "arrow.clockwise") }
                    .disabled(dev.scanning)
            }
        }
        .task { trashSize = await Sizer.measure(Paths.home + "/.Trash") }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            hasFDA = FileOps.hasFullDiskAccess()
            disk = FileOps.diskSpace()
        }
    }

    private func refreshAll() async {
        disk = FileOps.diskSpace()
        trashSize = await Sizer.measure(Paths.home + "/.Trash")
        await dev.scan()
        disk = FileOps.diskSpace()
    }

    // MARK: Sections

    private var fdaBanner: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "lock.shield.fill").font(.title).foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 6) {
                Text("Give MacCleaner Full Disk Access for complete results").font(.headline)
                Text("Without it, macOS hides app containers (Docker, Mail), iPhone backups and the Trash, so those sizes show as 0 or missing. Open Settings, turn MacCleaner on (use + to add it if it isn't listed), then relaunch the app.")
                    .font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Open Privacy & Security Settings") { FileOps.openFullDiskAccessSettings() }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
    }

    private var diskCard: some View {
        let used = max(disk.total - disk.free, 0)
        return GroupBox {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("Macintosh HD", systemImage: "internaldrive").font(.headline)
                    Spacer()
                    Text("\(Fmt.size(disk.free)) available of \(Fmt.size(disk.total))").monospacedDigit()
                }
                ProgressView(value: Double(used), total: Double(max(disk.total, 1)))
                    .tint(Double(used) / Double(max(disk.total, 1)) > 0.9 ? .red : .accentColor)
                Text("Available space includes purgeable space macOS can free on its own.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            .padding(6)
        }
    }

    private var statCards: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Developer tools found on this Mac").font(.title3.bold())
                if dev.scanning {
                    ProgressView().controlSize(.small)
                    Text("scanning \(dev.progressDone)/\(dev.progressTotal)…").font(.caption).foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 12) {
                StatCard(title: "Recommended", value: Fmt.size(dev.recommendedTotal),
                         subtitle: "Safe caches + tools you marked as unused", color: .green, symbol: "sparkles")
                StatCard(title: "Re-downloadable", value: Fmt.size(dev.safetyTotal(.redownload)),
                         subtitle: "SDKs, emulators, models: delete now, download later", color: .blue, symbol: Safety.redownload.symbol)
                StatCard(title: "Review first", value: Fmt.size(dev.safetyTotal(.caution)),
                         subtitle: "May hold your data: envs, Docker, backups", color: .orange, symbol: Safety.caution.symbol)
                StatCard(title: "Keep", value: Fmt.size(dev.safetyTotal(.keep)),
                         subtitle: "Needed by tools you use", color: .gray, symbol: Safety.keep.symbol)
            }
            HStack {
                Spacer()
                Button("Review in Developer Tools →") { selection = .devTools }
            }
        }
    }

    private var chartCard: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 10) {
                Text("Space by tool").font(.headline)
                if stats.isEmpty {
                    Text(dev.scanning ? "Measuring…" : "Nothing found yet.").foregroundStyle(.secondary)
                } else {
                    Chart(stats) { s in
                        BarMark(
                            x: .value("Size (GB)", Double(s.bytes) / 1_000_000_000),
                            y: .value("Tool", s.category.title)
                        )
                        .foregroundStyle(dev.unused.contains(s.category) ? Color.green : Color.accentColor)
                        .annotation(position: .trailing) {
                            Text(Fmt.size(s.bytes)).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .chartXAxisLabel("GB")
                    .frame(height: CGFloat(stats.count) * 30 + 30)
                    Text("Green bars are tools you marked as unused.").font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(6)
        }
    }

    private var profileCard: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 10) {
                Text("Tools I don't use").font(.headline)
                Text("Tick what you don't need. Everything in those groups is marked **Remove** and gets picked by **Select Recommended**.")
                    .font(.callout).foregroundStyle(.secondary)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 270), alignment: .topLeading)], alignment: .leading, spacing: 10) {
                    ForEach(ToolCategory.allCases.filter { $0 != .system }) { c in
                        Toggle(isOn: Binding(
                            get: { dev.unused.contains(c) },
                            set: { on in if on { dev.unused.insert(c) } else { dev.unused.remove(c) } }
                        )) {
                            VStack(alignment: .leading, spacing: 1) {
                                HStack(spacing: 6) {
                                    Text(c.title)
                                    let size = dev.categoryTotal(c)
                                    if size > 0 { Text(Fmt.size(size)).foregroundStyle(.secondary).monospacedDigit() }
                                }
                                Text(c.usedFor).font(.caption).foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .toggleStyle(.checkbox)
                    }
                }
            }
            .padding(6)
        }
    }

    private var flutterGuide: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 8) {
                Label("Dropping Android but keeping Flutter?", systemImage: "bird.fill").font(.headline)
                Text("""
                Flutter for **iOS, macOS and web** only needs the Flutter SDK, Xcode and CocoaPods. If you don't build Android apps you can remove:
                • **Android Studio**, the **Android SDK**, **emulators (AVDs)** → tick *Android*
                • **~/.gradle** (caches & wrapper versions) → tick *Gradle & Maven*
                • **JDKs**, unless you write Java/Kotlin elsewhere → tick *Java*
                • In each Flutter project, the `android/.gradle`, `android/app/build` and `build` folders (see **Project Junk**)
                Then tell Flutter to stop checking for Android:
                """)
                .fixedSize(horizontal: false, vertical: true)
                CommandBlock(command: "flutter config --no-enable-android\nflutter doctor")
                Text("Need Android again later? Install Android Studio (it downloads the SDK and its own JDK), then run:")
                    .fixedSize(horizontal: false, vertical: true)
                CommandBlock(command: "flutter config --enable-android\nflutter doctor --android-licenses")
            }
            .padding(6)
        }
    }

    private var trashCard: some View {
        GroupBox {
            HStack(spacing: 12) {
                Image(systemName: "trash.fill").font(.title2).foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Trash").font(.headline)
                    Text("Everything MacCleaner removes goes to the Trash first. Space is freed when you empty it.")
                        .font(.callout).foregroundStyle(.secondary)
                    if let trashMessage { Text(trashMessage).font(.caption).foregroundStyle(.orange) }
                }
                Spacer()
                SizeLabel(bytes: trashSize)
                Button("Empty Trash…") {
                    let alert = NSAlert()
                    alert.messageText = "Empty the Trash?"
                    alert.informativeText = "This permanently deletes everything in the Trash."
                    alert.addButton(withTitle: "Empty Trash")
                    alert.addButton(withTitle: "Cancel")
                    alert.buttons.first?.hasDestructiveAction = true
                    guard alert.runModal() == .alertFirstButtonReturn else { return }
                    trashMessage = FileOps.emptyTrash()
                    Task {
                        trashSize = await Sizer.measure(Paths.home + "/.Trash")
                        disk = FileOps.diskSpace()
                    }
                }
            }
            .padding(6)
        }
    }
}

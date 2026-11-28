import AppKit
import SwiftUI

struct SafetyBadge: View {
    let safety: Safety
    var body: some View {
        Label(safety.title, systemImage: safety.symbol)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(safety.color.opacity(0.15), in: Capsule())
            .foregroundStyle(safety.color)
            .fixedSize()
    }
}

struct SizeLabel: View {
    let bytes: Int64
    var body: some View {
        if bytes < 0 {
            ProgressView().controlSize(.small)
        } else {
            Text(Fmt.size(bytes))
                .monospacedDigit()
                .fontWeight(bytes >= 1_000_000_000 ? .semibold : .regular)
                .foregroundStyle(color)
        }
    }

    private var color: Color {
        switch bytes {
        case 5_000_000_000...: .red
        case 1_000_000_000...: .orange
        case 100_000_000...: .primary
        default: .secondary
        }
    }
}

struct CommandBlock: View {
    let command: String
    @State private var copied = false

    var body: some View {
        HStack(alignment: .top) {
            Text(command)
                .font(.system(.callout, design: .monospaced))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                FileOps.copy(command)
                copied = true
            } label: {
                Image(systemName: copied ? "checkmark" : "doc.on.doc")
            }
            .buttonStyle(.borderless)
            .help("Copy to clipboard")
        }
        .padding(10)
        .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(.quaternary))
    }
}

struct InfoBlock: View {
    let title: String
    let text: String
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.headline)
            Text(LocalizedStringKey(text))
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct PathRow: View {
    let path: String
    let size: Int64
    var label: String? = nil
    var canTrash = true
    var onTrash: (() -> Void)? = nil
    var onBreakdown: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 8) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: path))
                .resizable()
                .frame(width: 18, height: 18)
            VStack(alignment: .leading, spacing: 1) {
                Text(Paths.pretty(path))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(path)
                if let label {
                    Text(label).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            SizeLabel(bytes: size)
            Button { FileOps.reveal(path) } label: { Image(systemName: "magnifyingglass") }
                .buttonStyle(.borderless)
                .help("Show in Finder")
            if let onBreakdown {
                Button(action: onBreakdown) { Image(systemName: "chart.bar.doc.horizontal") }
                    .buttonStyle(.borderless)
                    .help("Breakdown: what's inside")
            }
            if canTrash, let onTrash {
                Button(action: onTrash) { Image(systemName: "trash") }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.red)
                    .help("Move to Trash")
            }
        }
        .padding(.vertical, 3)
    }
}

/// Shows the largest things inside a folder.
struct BreakdownView: View {
    let path: String
    var canTrash = true
    var onTrash: ((PathSize) -> Void)? = nil
    var onClose: (() -> Void)? = nil
    @State private var entries: [PathSize] = []
    @State private var loading = true

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Inside \(Paths.pretty(path))").font(.headline).lineLimit(1).truncationMode(.middle)
                if loading { ProgressView().controlSize(.small) }
                Spacer()
                if let onClose {
                    Button(action: onClose) { Image(systemName: "xmark.circle.fill") }.buttonStyle(.borderless)
                }
            }
            let maxSize = max(entries.first?.size ?? 1, 1)
            ForEach(entries.prefix(30)) { e in
                HStack(spacing: 8) {
                    Text(e.name).lineLimit(1).truncationMode(.middle).frame(maxWidth: 260, alignment: .leading)
                    ProgressView(value: Double(max(e.size, 0)), total: Double(maxSize))
                        .progressViewStyle(.linear)
                        .frame(minWidth: 60)
                    SizeLabel(bytes: e.size).frame(width: 76, alignment: .trailing)
                    Button { FileOps.reveal(e.path) } label: { Image(systemName: "magnifyingglass") }
                        .buttonStyle(.borderless)
                    if canTrash, let onTrash {
                        Button { onTrash(e) } label: { Image(systemName: "trash") }
                            .buttonStyle(.borderless)
                            .foregroundStyle(.red)
                    }
                }
                .font(.callout)
            }
            if !loading && entries.isEmpty {
                Text("Empty or not readable.").foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 8))
        .task(id: path) {
            loading = true
            entries = await Sizer.children(of: path)
            loading = false
        }
        .onReceive(NotificationCenter.default.publisher(for: .pathsTrashed)) { note in
            guard let trashed = note.object as? [String] else { return }
            let gone = Set(trashed)
            entries.removeAll { gone.contains($0.path) && !FileManager.default.fileExists(atPath: $0.path) }
        }
    }
}

struct StatCard: View {
    let title: String
    let value: String
    let subtitle: String
    let color: Color
    let symbol: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: symbol).font(.callout.weight(.medium)).foregroundStyle(color)
            Text(value).font(.system(size: 26, weight: .bold)).monospacedDigit()
            Text(subtitle).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: 100, alignment: .topLeading)
        .padding(14)
        .background(color.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(color.opacity(0.25)))
    }
}

// MARK: - Trash confirmation

struct TrashConfirmation: ViewModifier {
    @Binding var request: TrashRequest?
    var onFinished: (TrashRequest) -> Void
    @State private var failures: [TrashFailure] = []
    @State private var showFailures = false
    @State private var working = false

    func body(content: Content) -> some View {
        content
            .confirmationDialog(
                request?.title ?? "Move to Trash?",
                isPresented: Binding(get: { request != nil }, set: { if !$0 { request = nil } }),
                titleVisibility: .visible,
                presenting: request
            ) { req in
                Button("Move to Trash", role: .destructive) { perform(req) }
                Button("Cancel", role: .cancel) {}
            } message: { req in
                Text(message(for: req))
            }
            .alert("Some items couldn't be moved to the Trash", isPresented: $showFailures) {
                Button("Copy Terminal Command") {
                    FileOps.copy(FileOps.removalCommand(for: failures.map(\.path)))
                }
                Button("OK", role: .cancel) {}
            } message: {
                Text(failures.prefix(8).map { "• \(Paths.pretty($0.path)): \($0.reason)" }.joined(separator: "\n")
                     + "\n\nThese usually need administrator rights or Full Disk Access. You can paste the copied command into Terminal.")
            }
            .overlay {
                if working {
                    ProgressView("Moving to Trash…")
                        .padding(20)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                }
            }
    }

    private func message(for req: TrashRequest) -> String {
        var lines = req.names.prefix(8).map { "• \($0)" }
        if req.names.count > 8 { lines.append("…and \(req.names.count - 8) more") }
        lines.append("")
        lines.append("About \(Fmt.size(req.bytes)) is freed once you empty the Trash. Until then you can put things back from the Trash.")
        return lines.joined(separator: "\n")
    }

    private func perform(_ req: TrashRequest) {
        working = true
        Task {
            let f = await FileOps.trash(req.paths)
            working = false
            failures = f
            showFailures = !f.isEmpty
            let failed = Set(f.map(\.path))
            let trashed = req.paths.filter { !failed.contains($0) }
            if !trashed.isEmpty {
                NotificationCenter.default.post(name: .pathsTrashed, object: trashed)
            }
            onFinished(req)
        }
    }
}

extension Notification.Name {
    static let pathsTrashed = Notification.Name("MacCleaner.pathsTrashed")
}

extension View {
    func trashConfirmation(_ request: Binding<TrashRequest?>, onFinished: @escaping (TrashRequest) -> Void) -> some View {
        modifier(TrashConfirmation(request: request, onFinished: onFinished))
    }
}

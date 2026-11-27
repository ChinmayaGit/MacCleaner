import AppKit
import SwiftUI

@main
struct MacCleanerApp: App {
    @StateObject private var dev = DevToolsStore()
    @StateObject private var apps = AppsStore()
    @StateObject private var projects = ProjectsStore()
    @StateObject private var explorer = ExplorerStore()

    init() {
        // Lets the app show a Dock icon and window when launched with `swift run`.
        NSApplication.shared.setActivationPolicy(.regular)
    }

    var body: some Scene {
        Window("MacCleaner", id: "main") {
            ContentView()
                .environmentObject(dev)
                .environmentObject(apps)
                .environmentObject(projects)
                .environmentObject(explorer)
                .frame(minWidth: 1080, minHeight: 680)
                .onAppear { NSApp.activate() }
                .task { await dev.scan() }
        }
    }
}

enum SidebarItem: String, CaseIterable, Identifiable, Hashable {
    case overview, devTools, apps, projects, explorer

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: "Overview"
        case .devTools: "Developer Tools"
        case .apps: "Applications"
        case .projects: "Project Junk"
        case .explorer: "Disk Explorer"
        }
    }

    var symbol: String {
        switch self {
        case .overview: "gauge.with.dots.needle.33percent"
        case .devTools: "hammer"
        case .apps: "square.grid.2x2"
        case .projects: "folder.badge.gearshape"
        case .explorer: "externaldrive"
        }
    }
}

struct ContentView: View {
    @State private var selection: SidebarItem? = .overview

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                ForEach(SidebarItem.allCases) { item in
                    Label(item.title, systemImage: item.symbol).tag(item)
                }
            }
            .navigationSplitViewColumnWidth(min: 190, ideal: 210)
        } detail: {
            switch selection ?? .overview {
            case .overview: OverviewView(selection: $selection)
            case .devTools: DevToolsView()
            case .apps: AppsView()
            case .projects: ProjectsView()
            case .explorer: ExplorerView()
            }
        }
    }
}

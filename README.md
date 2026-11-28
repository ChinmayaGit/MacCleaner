<p align="left">
  <img src="icon/clean.png" alt="MacCleaner Logo" width="68it " />
</p>

# MacCleaner

A native macOS app (SwiftUI, macOS 14+) that shows what's using your disk, especially developer
tooling, explains what each thing is for, and tells you whether it's safe to delete or can be
re-downloaded later.

![Overview](pics/overview.png)

## Install

1. Download `MacCleaner-<version>.dmg` from the [Releases](../../releases/latest) page.
2. Open it and drag **MacCleaner** into **Applications**.
3. First launch: if macOS says it "cannot verify the developer", open
   System Settings › Privacy & Security, scroll down and click **Open Anyway**
   (or run `xattr -dr com.apple.quarantine /Applications/MacCleaner.app` in Terminal).
   This is only needed once, and only for builds that aren't notarized.

Works on Apple Silicon and Intel Macs running macOS 14 or newer.

## Making a release

```bash
./release.sh 1.0.0         # builds dist/MacCleaner-1.0.0.dmg + .zip (universal)
gh release create v1.0.0 dist/MacCleaner-1.0.0.dmg dist/MacCleaner-1.0.0.zip dist/SHA256SUMS.txt \
    --title "MacCleaner 1.0.0" --generate-notes
```

Set `DEVELOPER_ID` and `NOTARY_PROFILE` (see the top of [release.sh](release.sh)) to sign and
notarize with an Apple Developer ID so users get no Gatekeeper warning at all.

## Build from source

```bash
./build.sh                 # builds build/MacCleaner.app
open build/MacCleaner.app
# optional: cp -R build/MacCleaner.app /Applications/
```

or for development: `swift run`.

If macOS says the app can't be opened, right-click it › **Open** › **Open** (only needed once).

**Give it Full Disk Access** (System Settings › Privacy & Security › Full Disk Access › +), then
relaunch. Without it macOS hides Docker data, app containers, iPhone backups and the Trash.

## Screens

### Overview

Disk usage, how much space is safe to reclaim, space per tool, and a **"Tools I don't use"** list:
tick a tool (e.g. Android) and everything belonging to it is marked for removal. Also includes a
Flutter-without-Android guide and an Empty Trash button.

![Space by tool and tools I don't use](pics/overview-tools.png)

### Developer Tools

About 90 known locations: Android SDK/AVDs/Studio, Gradle, JDKs, Flutter/pub, Xcode/simulators,
pip/conda/pyenv/venvs/site-packages, Hugging Face/Ollama, npm/yarn/pnpm/nvm, Homebrew, Docker,
Rust, Go, VS Code/Cursor/JetBrains. Each item shows what it is, who needs it, how to get it back,
a Terminal command to clean it, where it lives, and a breakdown of what's inside.

![Developer Tools](pics/developer-tools.png)

### Applications

Every app's own size plus the data and caches it keeps in `~/Library`. Clear just the caches, or
uninstall the app together with all its files.

![Applications](pics/applications.png)

### Project Junk

Pick your projects folder and it finds everything you can rebuild with one command: `node_modules`,
Flutter `build`/`.dart_tool`, `Pods`, Gradle `.gradle`/`build`, SwiftPM `.build`, Python `venv`,
Rust `target`, `.next` and more.

![Project Junk](pics/project-junk.png)

### Disk Explorer

Folder-by-folder drill-down sorted by size, including hidden folders like `~/.gradle` and
`~/.android`. Double-click to open a folder; right-click to reveal, copy the path or trash it.

![Disk Explorer](pics/disk-explorer.png)

## Safety levels

| Label | Meaning |
|---|---|
| **Safe to delete** | Caches and build output, recreated automatically |
| **Re-downloadable** | SDKs, emulators, toolchains, models: delete now, download again when needed |
| **Review first** | May contain your data (conda envs, Docker volumes, backups, settings) |
| **Keep** | Needed by tools you use; uninstall with the shown command if you don't |

Nothing is deleted permanently: items go to the Trash, and space is freed when you empty it.
System-owned locations (e.g. `/Library/Java/JavaVirtualMachines`) and things that should be cleaned
by their own tool (Docker, simulators, conda packages, Homebrew) show a Terminal command instead.

## Project layout

```
Sources/MacCleaner/
├── App.swift                 # entry point, sidebar navigation
├── Models/Models.swift       # Safety levels, categories, items
├── Core/
│   ├── Catalog.swift         # knowledge base of known locations — add new ones here
│   ├── FileSystem.swift      # size measuring (fts), globbing, trash, disk space
│   ├── DevToolsStore.swift   # Developer Tools scanning
│   ├── AppsStore.swift       # app + Library data discovery
│   ├── ProjectsStore.swift   # project build-folder finder
│   └── ExplorerStore.swift   # Disk Explorer
└── Views/                    # one SwiftUI view per screen + shared components
```
# MacCleaner

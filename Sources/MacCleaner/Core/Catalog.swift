import Foundation

/// The knowledge base: known developer-tool locations, what they are, who needs them,
/// and how to get them back.
enum Catalog {
    static let items: [CleanupItem] =
        android + gradle + java + flutter + xcode + python + ml + node + homebrew + docker + rust + go + editors + system

    private static let codeApps = "{Code,Code - Insiders,Cursor,Windsurf,VSCodium}"

    // MARK: Android

    static let android: [CleanupItem] = [
        CleanupItem(
            id: "android.sdk", name: "Android SDK", category: .android, safety: .redownload,
            paths: ["~/Library/Android/sdk", "~/Android/Sdk"],
            what: "Everything SDK Manager downloads: `platforms` (one per Android version), `build-tools`, `platform-tools` (adb), the `emulator`, `ndk`, `cmake` and `system-images`. Usually 5–30 GB. Open **Breakdown**: `system-images` and `ndk` are normally the biggest parts, and you can delete single versions inside them.",
            neededBy: "Android Studio, Gradle Android builds, Flutter / React Native **only when building for Android**, adb. Flutter for iOS, macOS and web does **not** need it.",
            restore: "Install Android Studio and use Settings › Languages & Frameworks › Android SDK, or run `sdkmanager \"platform-tools\" \"platforms;android-35\"`. `flutter doctor` lists exactly what's missing."
        ),
        CleanupItem(
            id: "android.avd", name: "Emulators (Android Virtual Devices)", category: .android, safety: .redownload,
            paths: ["~/.android/avd"],
            what: "Every virtual phone or tablet you created in Device Manager. Each AVD has its own disk image with installed apps, data and snapshots, usually 2–15 GB each. Use **Breakdown** to delete single devices.",
            neededBy: "Android Emulator only.",
            restore: "Android Studio › Device Manager › Create Device. The system image downloads again if you also removed it from the SDK."
        ),
        CleanupItem(
            id: "android.cache", name: "Android tools cache", category: .android, safety: .safe,
            paths: ["~/.android/cache", "~/.android/build-cache"],
            what: "Temporary downloads and caches from SDK Manager and older Android Gradle plugins.",
            neededBy: "Nothing. Rebuilt automatically.",
            restore: "Automatic."
        ),
        CleanupItem(
            id: "android.studio", name: "Android Studio (app)", category: .android, safety: .redownload,
            paths: ["/Applications/Android Studio*.app", "~/Applications/Android Studio*.app"],
            what: "The Android Studio IDE itself (~3 GB). It includes its own Java runtime.",
            neededBy: "Android development. Not needed for Flutter if you only target iOS/web/macOS and code in VS Code.",
            restore: "Download from developer.android.com/studio or run `brew install --cask android-studio`."
        ),
        CleanupItem(
            id: "android.studio.support", name: "Android Studio settings & plugins", category: .android, safety: .caution,
            paths: ["~/Library/Application Support/Google/AndroidStudio*"],
            what: "Settings, keymaps and installed plugins. There's one folder per Android Studio version, and folders for **old versions** are leftover clutter.",
            neededBy: "Android Studio.",
            restore: "Settings are lost. Plugins can be reinstalled from the marketplace."
        ),
        CleanupItem(
            id: "android.studio.caches", name: "Android Studio caches & indexes", category: .android, safety: .safe,
            paths: ["~/Library/Caches/Google/AndroidStudio*"],
            what: "Code indexes, local history and other caches, one folder per version. Often several GB, especially from old versions.",
            neededBy: "Android Studio rebuilds them on the next launch (the first indexing is slower).",
            restore: "Automatic."
        ),
        CleanupItem(
            id: "android.studio.logs", name: "Android Studio logs", category: .android, safety: .safe,
            paths: ["~/Library/Logs/Google/AndroidStudio*"],
            what: "IDE log files.", neededBy: "Nothing.", restore: "Not needed."
        ),
        CleanupItem(
            id: "android.konan", name: "Kotlin/Native toolchains", category: .android, safety: .redownload,
            paths: ["~/.konan"],
            what: "Kotlin/Native compilers and dependencies downloaded for Kotlin Multiplatform projects (1–3 GB).",
            neededBy: "Kotlin Multiplatform / Compose Multiplatform iOS builds.",
            restore: "Downloaded automatically on the next KMP build."
        ),
    ]

    // MARK: Gradle / Maven

    static let gradle: [CleanupItem] = [
        CleanupItem(
            id: "gradle.caches", name: "Gradle caches", category: .gradle, safety: .safe,
            paths: ["~/.gradle/caches"],
            what: "Downloaded libraries (jars/aars), transformed artifacts and the build cache for **every** Gradle project you have built. Commonly 3–20 GB.",
            neededBy: "Android builds, Flutter Android builds, Kotlin/Java projects. Everything is downloaded again on the next build.",
            restore: "Automatic on the next `./gradlew build` / `flutter build apk` (that first build is slower)."
        ),
        CleanupItem(
            id: "gradle.wrapper", name: "Gradle versions (wrapper dists)", category: .gradle, safety: .safe,
            paths: ["~/.gradle/wrapper/dists"],
            what: "Full Gradle distributions (150 MB–1 GB each) downloaded by each project's `gradlew`. Old versions pile up.",
            neededBy: "Gradle builds.",
            restore: "Automatic: `gradlew` downloads the version a project needs."
        ),
        CleanupItem(
            id: "gradle.jdks", name: "Gradle auto-provisioned JDKs", category: .gradle, safety: .redownload,
            paths: ["~/.gradle/jdks"],
            what: "JDKs Gradle downloaded by itself for toolchain support.",
            neededBy: "Gradle builds that request a specific Java version.",
            restore: "Automatic on the next build."
        ),
        CleanupItem(
            id: "gradle.daemon", name: "Gradle daemon logs & native libs", category: .gradle, safety: .safe,
            paths: ["~/.gradle/daemon", "~/.gradle/native", "~/.gradle/.tmp"],
            what: "Log files from Gradle background daemons, plus extracted native helpers.",
            neededBy: "Nothing.", restore: "Automatic."
        ),
        CleanupItem(
            id: "maven.repo", name: "Maven local repository", category: .gradle, safety: .safe,
            paths: ["~/.m2/repository"],
            what: "Libraries downloaded by Maven (and some Gradle/Kotlin projects).",
            neededBy: "Maven/Java builds.", restore: "Downloaded again on the next `mvn` build."
        ),
    ]

    // MARK: Java

    static let java: [CleanupItem] = [
        CleanupItem(
            id: "java.system", name: "System-wide JDKs", category: .java, safety: .redownload,
            paths: ["/Library/Java/JavaVirtualMachines/*"],
            what: "JDKs installed from Oracle, Temurin or Zulu installers (or Homebrew casks), 300–500 MB each. You often end up with several versions.",
            neededBy: "Gradle/Android builds, Flutter **Android** builds, Java/Kotlin/Scala development, a few tools (Jenkins, Minecraft servers…). Android Studio ships its own JDK, so these are often not needed.",
            restore: "`brew install --cask temurin` or download from adoptium.net.",
            mode: .commandOnly, needsAdmin: true
        ),
        CleanupItem(
            id: "java.user", name: "JDKs downloaded by IDEs", category: .java, safety: .redownload,
            paths: ["~/Library/Java/JavaVirtualMachines/*"],
            what: "JDKs downloaded from inside IntelliJ IDEA / Android Studio (Project Structure › SDKs › Download JDK).",
            neededBy: "Projects configured to use that JDK.",
            restore: "Download again from the IDE in one click."
        ),
        CleanupItem(
            id: "java.brew", name: "Homebrew OpenJDK", category: .java, safety: .redownload,
            paths: ["/opt/homebrew/Cellar/openjdk*", "/usr/local/Cellar/openjdk*"],
            what: "OpenJDK installed with `brew install openjdk`.",
            neededBy: "Same as other JDKs.",
            restore: "`brew install openjdk` (or `openjdk@17`).",
            command: "brew uninstall openjdk     # or openjdk@17, openjdk@11 …", mode: .commandOnly
        ),
        CleanupItem(
            id: "java.sdkman", name: "SDKMAN candidates", category: .java, safety: .redownload,
            paths: ["~/.sdkman/candidates", "~/.sdkman/archives", "~/.sdkman/tmp"],
            what: "JDKs, Gradle, Kotlin etc. installed through SDKMAN.",
            neededBy: "Whatever you installed with `sdk install`.",
            restore: "`sdk install java <version>`",
            command: "sdk list java   # see installed\nsdk uninstall java <version>\nsdk flush", mode: .commandOnly
        ),
    ]

    // MARK: Flutter

    static let flutter: [CleanupItem] = [
        CleanupItem(
            id: "flutter.sdk", name: "Flutter SDK", category: .flutter, safety: .keep,
            paths: ["~/flutter", "~/development/flutter", "~/Developer/flutter", "~/dev/flutter", "~/sdk/flutter",
                    "~/src/flutter", "~/tools/flutter", "~/Documents/flutter", "~/Documents/development/flutter",
                    "/opt/flutter", "/opt/homebrew/Caskroom/flutter", "~/fvm/versions/*"],
            what: "The Flutter framework plus the Dart SDK and engine binaries (in `bin/cache`). 1.5–3 GB per version. With FVM you may have several versions; each one shows up separately.",
            neededBy: "All Flutter development.",
            restore: "`git clone https://github.com/flutter/flutter.git` or `fvm install <version>`. Tip: `bin/cache` alone can be deleted to free ~1 GB, and `flutter precache` brings it back."
        ),
        CleanupItem(
            id: "flutter.pubcache", name: "Pub package cache", category: .flutter, safety: .safe,
            paths: ["~/.pub-cache"],
            what: "All Dart/Flutter packages downloaded for all your projects. Note: `~/.pub-cache/bin` holds globally activated tools (e.g. `fvm`, `flutterfire`) if you use `dart pub global activate`.",
            neededBy: "Flutter/Dart projects. Packages download again with `flutter pub get`.",
            restore: "`flutter pub get` in each project (re-activate any global tools).",
            command: "flutter pub cache clean"
        ),
        CleanupItem(
            id: "flutter.dartserver", name: "Dart analysis server cache", category: .flutter, safety: .safe,
            paths: ["~/.dartServer", "~/.dart-tool", "~/.dart"],
            what: "Caches from the Dart analyzer used by VS Code / Android Studio.",
            neededBy: "Nothing. Rebuilt when you open a project.", restore: "Automatic."
        ),
    ]

    // MARK: Xcode

    static let xcode: [CleanupItem] = [
        CleanupItem(
            id: "xcode.derived", name: "Xcode DerivedData", category: .xcode, safety: .safe,
            paths: ["~/Library/Developer/Xcode/DerivedData"],
            what: "Build products and indexes for every Xcode project, including Flutter / React Native iOS builds. Often 5–50 GB.",
            neededBy: "Nothing. Rebuilt on the next build.", restore: "Automatic.",
            mode: .contents
        ),
        CleanupItem(
            id: "xcode.devicesupport", name: "Device support files", category: .xcode, safety: .safe,
            paths: ["~/Library/Developer/Xcode/{iOS,watchOS,tvOS,visionOS} DeviceSupport"],
            what: "Debug symbols copied from every iOS/watchOS version of every physical device you have connected, 2–5 GB each. Old iOS versions are dead weight.",
            neededBy: "Debugging on a physical device with that OS version.",
            restore: "Copied again automatically the next time you connect the device.",
            mode: .contents
        ),
        CleanupItem(
            id: "xcode.archives", name: "Xcode Archives", category: .xcode, safety: .caution,
            paths: ["~/Library/Developer/Xcode/Archives"],
            what: "Archived builds you exported or uploaded to TestFlight/App Store. They contain the dSYMs needed to read crash reports.",
            neededBy: "Symbolicating crash reports of shipped versions.",
            restore: "Can't be recreated exactly. Keep archives of versions still in users' hands and delete old ones."
        ),
        CleanupItem(
            id: "xcode.simdevices", name: "iOS Simulators (devices & their data)", category: .xcode, safety: .redownload,
            paths: ["~/Library/Developer/CoreSimulator/Devices"],
            what: "Every simulator device with its installed apps and data.",
            neededBy: "Running apps in the iOS Simulator.",
            restore: "Xcode recreates default simulators. Add more in Window › Devices and Simulators.",
            command: "xcrun simctl delete unavailable   # sims for runtimes you no longer have\nxcrun simctl erase all            # wipe data of all simulators",
            mode: .commandOnly
        ),
        CleanupItem(
            id: "xcode.simcaches", name: "Simulator caches", category: .xcode, safety: .safe,
            paths: ["~/Library/Developer/CoreSimulator/Caches"],
            what: "dyld shared caches generated for simulators.",
            neededBy: "Nothing. Regenerated automatically.", restore: "Automatic.", mode: .contents
        ),
        CleanupItem(
            id: "xcode.runtimes", name: "Simulator runtimes (iOS 17, 18…)", category: .xcode, safety: .redownload,
            paths: ["/Library/Developer/CoreSimulator/Images", "/Library/Developer/CoreSimulator/Cryptex"],
            what: "Simulator OS images, ~7–9 GB per runtime. Old runtimes are often forgotten.",
            neededBy: "Simulators running that OS version.",
            restore: "Xcode › Settings › Components › download.",
            command: "xcrun simctl runtime list\nxcrun simctl runtime delete <runtime-identifier>\n# or Xcode › Settings › Components › (–)",
            mode: .commandOnly
        ),
        CleanupItem(
            id: "xcode.caches", name: "Xcode caches & previews", category: .xcode, safety: .safe,
            paths: ["~/Library/Caches/com.apple.dt.Xcode", "~/Library/Developer/Xcode/UserData/Previews",
                    "~/Library/Developer/Xcode/UserData/IB Support", "~/Library/Developer/Xcode/Products"],
            what: "Xcode download caches, SwiftUI preview builds and Interface Builder caches.",
            neededBy: "Nothing.", restore: "Automatic."
        ),
        CleanupItem(
            id: "xcode.spm", name: "Swift Package Manager cache", category: .xcode, safety: .safe,
            paths: ["~/Library/Caches/org.swift.swiftpm", "~/Library/org.swift.swiftpm"],
            what: "Downloaded Swift packages.", neededBy: "Swift projects. Packages are fetched again.",
            restore: "Automatic on the next package resolve."
        ),
        CleanupItem(
            id: "xcode.cocoapods", name: "CocoaPods cache & specs", category: .xcode, safety: .safe,
            paths: ["~/Library/Caches/CocoaPods", "~/.cocoapods/repos"],
            what: "Downloaded pods and the CocoaPods spec repo (used by Flutter & React Native iOS builds).",
            neededBy: "`pod install`. Everything is downloaded again.", restore: "`pod install` / `pod repo update`.",
            command: "pod cache clean --all"
        ),
        CleanupItem(
            id: "xcode.carthage", name: "Carthage cache", category: .xcode, safety: .safe,
            paths: ["~/Library/Caches/org.carthage.CarthageKit"],
            what: "Carthage dependency cache.", neededBy: "Nothing.", restore: "Automatic."
        ),
        CleanupItem(
            id: "xcode.app", name: "Xcode (app)", category: .xcode, safety: .keep,
            paths: ["/Applications/Xcode*.app"],
            what: "Xcode itself, 10–15 GB+ per copy. Old betas installed next to the release are common space hogs.",
            neededBy: "iOS/macOS development, Flutter iOS/macOS builds, CocoaPods.",
            restore: "Mac App Store or developer.apple.com/download."
        ),
    ]

    // MARK: Python

    static let python: [CleanupItem] = [
        CleanupItem(
            id: "py.pip", name: "pip download cache", category: .python, safety: .safe,
            paths: ["~/Library/Caches/pip", "~/.cache/pip"],
            what: "Wheels and downloads cached by pip. Can grow to several GB (e.g. torch, tensorflow).",
            neededBy: "Nothing. pip downloads again when needed.", restore: "Automatic.",
            command: "pip3 cache purge"
        ),
        CleanupItem(
            id: "py.uv", name: "uv cache", category: .python, safety: .safe,
            paths: ["~/.cache/uv", "~/Library/Caches/uv"],
            what: "Package cache for the `uv` tool.", neededBy: "Nothing.", restore: "Automatic.",
            command: "uv cache clean"
        ),
        CleanupItem(
            id: "py.uvpython", name: "uv-managed Python versions", category: .python, safety: .redownload,
            paths: ["~/.local/share/uv/python/*"],
            what: "Python interpreters downloaded by `uv python install`.",
            neededBy: "Projects pinned to that Python version.", restore: "`uv python install <version>`"
        ),
        CleanupItem(
            id: "py.pyenv", name: "pyenv Python versions", category: .python, safety: .redownload,
            paths: ["~/.pyenv/versions/*"],
            what: "Python versions compiled by pyenv, ~200 MB each plus their installed packages.",
            neededBy: "Projects using that version (`.python-version`).",
            restore: "`pyenv install <version>` and reinstall packages."
        ),
        CleanupItem(
            id: "py.conda", name: "Anaconda / Miniconda install", category: .python, safety: .caution,
            paths: ["~/miniconda3", "~/anaconda3", "~/miniforge3", "~/mambaforge", "~/opt/anaconda3", "~/opt/miniconda3",
                    "/opt/anaconda3", "/opt/miniconda3", "/opt/homebrew/anaconda3",
                    "/opt/homebrew/Caskroom/miniconda", "/opt/homebrew/Caskroom/miniforge", "/opt/homebrew/Caskroom/anaconda"],
            what: "A full Anaconda is 5–10 GB. Your environments live in `envs/` and the package cache in `pkgs/`. Use **Breakdown**.",
            neededBy: "Anything you run with conda environments (Jupyter, data science).",
            restore: "Reinstall Miniconda and recreate envs from `environment.yml` (`conda env export > environment.yml` first!)."
        ),
        CleanupItem(
            id: "py.condapkgs", name: "Conda package cache", category: .python, safety: .safe,
            paths: ["~/{miniconda3,anaconda3,miniforge3,mambaforge}/pkgs", "~/opt/{anaconda3,miniconda3}/pkgs", "~/.conda/pkgs"],
            what: "Downloaded package tarballs and extracted copies.",
            neededBy: "Nothing that's already installed.", restore: "Downloaded again if needed.",
            command: "conda clean --all -y", mode: .commandOnly
        ),
        CleanupItem(
            id: "py.condaenvs", name: "Conda environments", category: .python, safety: .caution,
            paths: ["~/{miniconda3,anaconda3,miniforge3,mambaforge}/envs/*", "~/opt/{anaconda3,miniconda3}/envs/*", "~/.conda/envs/*"],
            what: "Each environment is a full copy of Python plus its packages (often 1–5 GB).",
            neededBy: "Projects that use that env.",
            restore: "`conda env create -f environment.yml`",
            command: "conda env list\nconda env remove -n <name>"
        ),
        CleanupItem(
            id: "py.venvs", name: "Central virtualenvs (pipenv / poetry / virtualenvwrapper)", category: .python, safety: .caution,
            paths: ["~/.local/share/virtualenvs/*", "~/.virtualenvs/*", "~/Library/Caches/pypoetry/virtualenvs/*"],
            what: "Virtual environments stored outside your projects, so they're easy to forget. Each has its own copy of all packages.",
            neededBy: "The project that created it. Envs for deleted projects are pure waste.",
            restore: "`pipenv install` / `poetry install` in the project."
        ),
        CleanupItem(
            id: "py.poetrycache", name: "Poetry download cache", category: .python, safety: .safe,
            paths: ["~/Library/Caches/pypoetry/cache", "~/Library/Caches/pypoetry/artifacts"],
            what: "Packages downloaded by Poetry.", neededBy: "Nothing.", restore: "Automatic.",
            command: "poetry cache clear --all PyPI"
        ),
        CleanupItem(
            id: "py.user", name: "pip --user packages", category: .python, safety: .caution,
            paths: ["~/Library/Python/*", "~/.local/lib/python*"],
            what: "Packages installed with `pip install --user`, per Python version. These don't show up in any project, so they're easy to miss.",
            neededBy: "Scripts/tools that import them (e.g. CLI tools in `~/Library/Python/3.x/bin`).",
            restore: "`pip3 install --user <package>`",
            command: "pip3 list --user\npip3 uninstall <package>"
        ),
        CleanupItem(
            id: "py.brewsite", name: "Global packages in Homebrew Python", category: .python, safety: .caution,
            paths: ["/opt/homebrew/lib/python3*/site-packages", "/usr/local/lib/python3*/site-packages"],
            what: "Packages pip-installed globally into Homebrew's Python (with `--break-system-packages` or older pip). Big ML libraries here are often forgotten.",
            neededBy: "Scripts run with the Homebrew `python3`.",
            restore: "`pip3 install <package>` (better: use a venv).",
            command: "/opt/homebrew/bin/python3 -m pip list\n/opt/homebrew/bin/python3 -m pip uninstall <package>", mode: .commandOnly
        ),
        CleanupItem(
            id: "py.brewpythons", name: "Homebrew Python versions", category: .python, safety: .redownload,
            paths: ["/opt/homebrew/Cellar/python@*", "/usr/local/Cellar/python@*"],
            what: "Python versions installed with Homebrew. Some are pulled in as dependencies of other formulae.",
            neededBy: "Your scripts and other brew packages that depend on them.",
            restore: "`brew install python@3.x`",
            command: "brew uses --installed python@3.11   # check nothing depends on it\nbrew uninstall python@3.11", mode: .commandOnly
        ),
        CleanupItem(
            id: "py.framework", name: "python.org installs", category: .python, safety: .redownload,
            paths: ["/Library/Frameworks/Python.framework/Versions/*"],
            what: "Python versions installed with the python.org installer, each with its own site-packages.",
            neededBy: "Scripts using that `python3.x`.", restore: "Download the installer from python.org.",
            mode: .commandOnly, needsAdmin: true
        ),
        CleanupItem(
            id: "py.toolcaches", name: "Python tool caches", category: .python, safety: .safe,
            paths: ["~/.cache/pre-commit", "~/.cache/black", "~/.cache/pypoetry", "~/.cache/pdm", "~/Library/Caches/pdm",
                    "~/.cache/pipenv", "~/Library/Caches/pipenv", "~/Library/Caches/pip-tools"],
            what: "Caches from pre-commit, black, pdm, pipenv…", neededBy: "Nothing.", restore: "Automatic."
        ),
    ]

    // MARK: AI / ML

    static let ml: [CleanupItem] = [
        CleanupItem(
            id: "ml.hf", name: "Hugging Face models & datasets", category: .ml, safety: .redownload,
            paths: ["~/.cache/huggingface"],
            what: "Models/datasets downloaded by `transformers`, `diffusers`, `datasets`… Single models are often 1–30 GB.",
            neededBy: "Code that loads those models.",
            restore: "Downloaded automatically the next time the model is loaded.",
            command: "huggingface-cli delete-cache   # interactive picker"
        ),
        CleanupItem(
            id: "ml.torch", name: "PyTorch hub cache", category: .ml, safety: .redownload,
            paths: ["~/.cache/torch"],
            what: "Pretrained weights downloaded by torchvision / torch.hub.", neededBy: "Code using those weights.",
            restore: "Automatic."
        ),
        CleanupItem(
            id: "ml.ollama", name: "Ollama models", category: .ml, safety: .redownload,
            paths: ["~/.ollama/models"],
            what: "Local LLMs pulled with Ollama (2–40 GB each).", neededBy: "Ollama.",
            restore: "`ollama pull <model>`", command: "ollama list\nollama rm <model>", mode: .commandOnly
        ),
        CleanupItem(
            id: "ml.lmstudio", name: "LM Studio models", category: .ml, safety: .redownload,
            paths: ["~/.lmstudio/models", "~/.cache/lm-studio/models"],
            what: "Local LLMs downloaded in LM Studio.", neededBy: "LM Studio.", restore: "Download again in LM Studio."
        ),
        CleanupItem(
            id: "ml.other", name: "Other model caches", category: .ml, safety: .redownload,
            paths: ["~/.keras", "~/.cache/whisper", "~/.cache/clip", "~/.cache/kagglehub", "~/.cache/ultralytics",
                    "~/Library/Caches/com.apple.coreml"],
            what: "Keras, Whisper, CLIP, Kaggle and YOLO downloads.", neededBy: "Code using those models.",
            restore: "Automatic on next use."
        ),
    ]

    // MARK: Node

    static let node: [CleanupItem] = [
        CleanupItem(
            id: "node.npm", name: "npm cache", category: .node, safety: .safe,
            paths: ["~/.npm/_cacache", "~/.npm/_npx"],
            what: "Every package npm ever downloaded, plus `npx` downloads.", neededBy: "Nothing.",
            restore: "Automatic.", command: "npm cache clean --force"
        ),
        CleanupItem(
            id: "node.yarn", name: "Yarn cache", category: .node, safety: .safe,
            paths: ["~/Library/Caches/Yarn", "~/.yarn/berry/cache", "~/.cache/yarn"],
            what: "Packages cached by Yarn.", neededBy: "Nothing.", restore: "Automatic.", command: "yarn cache clean"
        ),
        CleanupItem(
            id: "node.pnpm", name: "pnpm store", category: .node, safety: .safe,
            paths: ["~/Library/pnpm/store", "~/.local/share/pnpm/store", "~/.pnpm-store"],
            what: "pnpm's global content-addressable store.", neededBy: "pnpm installs (re-downloaded).",
            restore: "`pnpm install`", command: "pnpm store prune"
        ),
        CleanupItem(
            id: "node.bun", name: "Bun cache", category: .node, safety: .safe,
            paths: ["~/.bun/install/cache"],
            what: "Bun package cache.", neededBy: "Nothing.", restore: "Automatic.", command: "bun pm cache rm"
        ),
        CleanupItem(
            id: "node.versions", name: "Node.js versions (nvm / volta / fnm)", category: .node, safety: .redownload,
            paths: ["~/.nvm/versions/node/*", "~/.volta/tools/image/node/*", "~/.fnm/node-versions/*",
                    "~/Library/Application Support/fnm/node-versions/*"],
            what: "Each installed Node version (~100–200 MB) with its global packages.",
            neededBy: "Projects pinned to that version.", restore: "`nvm install <version>`",
            command: "nvm ls\nnvm uninstall <version>"
        ),
        CleanupItem(
            id: "node.browsers", name: "Test browsers (Playwright, Puppeteer, Cypress)", category: .node, safety: .redownload,
            paths: ["~/Library/Caches/ms-playwright", "~/.cache/puppeteer", "~/Library/Caches/Cypress"],
            what: "Full Chromium/Firefox/WebKit builds downloaded for browser testing, often several versions.",
            neededBy: "E2E tests.", restore: "`npx playwright install` / `npx cypress install`."
        ),
        CleanupItem(
            id: "node.buildcaches", name: "Electron & node-gyp caches", category: .node, safety: .safe,
            paths: ["~/Library/Caches/electron", "~/Library/Caches/electron-builder", "~/Library/Caches/node-gyp", "~/.node-gyp"],
            what: "Electron binaries and native-addon headers.", neededBy: "Nothing.", restore: "Automatic."
        ),
        CleanupItem(
            id: "node.globals", name: "Global npm packages", category: .node, safety: .caution,
            paths: ["/opt/homebrew/lib/node_modules", "/usr/local/lib/node_modules"],
            what: "Packages installed with `npm install -g`.", neededBy: "CLI tools you run globally.",
            restore: "`npm install -g <package>`",
            command: "npm ls -g --depth=0\nnpm uninstall -g <package>", mode: .commandOnly
        ),
        CleanupItem(
            id: "node.expo", name: "Expo / React Native caches", category: .node, safety: .safe,
            paths: ["~/.expo", "~/Library/Caches/com.facebook.ReactNativeBuild"],
            what: "Expo CLI downloads and React Native build caches.", neededBy: "Nothing.", restore: "Automatic."
        ),
    ]

    // MARK: Homebrew

    static let homebrew: [CleanupItem] = [
        CleanupItem(
            id: "brew.cache", name: "Homebrew download cache", category: .homebrew, safety: .safe,
            paths: ["~/Library/Caches/Homebrew"],
            what: "Bottles and installers Homebrew downloaded. Not needed after installing.",
            neededBy: "Nothing.", restore: "Automatic.", command: "brew cleanup --prune=all"
        ),
        CleanupItem(
            id: "brew.cellar", name: "Homebrew packages (formulae)", category: .homebrew, safety: .keep,
            paths: ["/opt/homebrew/Cellar", "/usr/local/Cellar"],
            what: "Everything installed with `brew install`, including old versions that `brew cleanup` removes.",
            neededBy: "Your command line tools.", restore: "`brew install <name>`",
            command: "brew leaves              # packages you installed yourself\nbrew uninstall <name>\nbrew autoremove          # drop unused dependencies\nbrew cleanup             # remove old versions",
            mode: .commandOnly
        ),
        CleanupItem(
            id: "brew.caskroom", name: "Homebrew casks", category: .homebrew, safety: .keep,
            paths: ["/opt/homebrew/Caskroom", "/usr/local/Caskroom"],
            what: "Metadata/installers for apps installed with `brew install --cask`.",
            neededBy: "Those apps.", restore: "`brew install --cask <name>`",
            command: "brew list --cask\nbrew uninstall --cask --zap <name>", mode: .commandOnly
        ),
    ]

    // MARK: Docker

    static let docker: [CleanupItem] = [
        CleanupItem(
            id: "docker.desktop", name: "Docker Desktop disk image", category: .docker, safety: .caution,
            paths: ["~/Library/Containers/com.docker.docker/Data"],
            what: "Docker Desktop's virtual disk (`Docker.raw`) holding all images, containers, volumes and build cache. It doesn't shrink by itself.",
            neededBy: "Docker. Volumes may hold database data!",
            restore: "Images are pulled again. Volume data is gone unless backed up.",
            command: "docker system df          # what uses space\ndocker system prune -a    # unused images, containers, networks, build cache\ndocker volume prune       # unused volumes (data!)\n# Docker Desktop › Settings › Resources › Virtual disk limit",
            mode: .commandOnly
        ),
        CleanupItem(
            id: "docker.orbstack", name: "OrbStack data", category: .docker, safety: .caution,
            paths: ["~/.orbstack", "~/Library/Group Containers/HUAQ24HBR6.dev.orbstack"],
            what: "OrbStack's containers, images and Linux machines.", neededBy: "OrbStack.",
            restore: "Pull images again.", command: "docker system prune -a\norb list", mode: .commandOnly
        ),
        CleanupItem(
            id: "docker.colima", name: "Colima / Lima VMs", category: .docker, safety: .caution,
            paths: ["~/.colima", "~/.lima"],
            what: "Virtual machines used by Colima/Lima.", neededBy: "Colima.",
            restore: "`colima start` recreates it.", command: "colima delete", mode: .commandOnly
        ),
    ]

    // MARK: Rust / Go

    static let rust: [CleanupItem] = [
        CleanupItem(
            id: "rust.registry", name: "Cargo registry & git cache", category: .rust, safety: .safe,
            paths: ["~/.cargo/registry", "~/.cargo/git"],
            what: "Downloaded crate sources.", neededBy: "Nothing. Cargo downloads again.", restore: "Automatic."
        ),
        CleanupItem(
            id: "rust.toolchains", name: "Rust toolchains", category: .rust, safety: .redownload,
            paths: ["~/.rustup/toolchains/*"],
            what: "Installed Rust toolchains (stable, nightly, old versions), ~1 GB each.",
            neededBy: "Projects using that toolchain.", restore: "`rustup toolchain install <name>`",
            command: "rustup toolchain list\nrustup toolchain uninstall <name>"
        ),
    ]

    static let go: [CleanupItem] = [
        CleanupItem(
            id: "go.mod", name: "Go module cache", category: .go, safety: .safe,
            paths: ["~/go/pkg/mod"],
            what: "Downloaded Go modules.", neededBy: "Nothing.", restore: "Automatic.",
            command: "go clean -modcache", mode: .commandOnly
        ),
        CleanupItem(
            id: "go.build", name: "Go build cache", category: .go, safety: .safe,
            paths: ["~/Library/Caches/go-build"],
            what: "Compiled package cache.", neededBy: "Nothing.", restore: "Automatic.", command: "go clean -cache"
        ),
    ]

    // MARK: Editors

    static let editors: [CleanupItem] = [
        CleanupItem(
            id: "vscode.cache", name: "VS Code / Cursor caches", category: .editors, safety: .safe,
            paths: ["~/Library/Application Support/\(codeApps)/{Cache,CachedData,CachedExtensionVSIXs,CachedProfilesData,Code Cache,GPUCache,DawnCache,DawnGraphiteCache,logs}",
                    "~/Library/Application Support/\(codeApps)/Service Worker/CacheStorage",
                    "~/Library/Caches/com.microsoft.VSCode*", "~/Library/Caches/com.todesktop.*"],
            what: "Editor caches, downloaded extension installers (`CachedExtensionVSIXs`) and logs.",
            neededBy: "Nothing. Quit the editor first.", restore: "Automatic."
        ),
        CleanupItem(
            id: "vscode.workspace", name: "VS Code / Cursor workspace storage", category: .editors, safety: .safe,
            paths: ["~/Library/Application Support/\(codeApps)/User/workspaceStorage"],
            what: "Per-project state stored by extensions (language server indexes for Dart, Python, C++, Copilot…). Can reach several GB, mostly for projects you no longer open.",
            neededBy: "Remembering per-project UI state. Extensions rebuild their indexes.",
            restore: "Automatic (you lose things like open tabs per project).", mode: .contents
        ),
        CleanupItem(
            id: "vscode.ext", name: "Editor extensions", category: .editors, safety: .caution,
            paths: ["~/.vscode/extensions", "~/.vscode-insiders/extensions", "~/.cursor/extensions", "~/.windsurf/extensions"],
            what: "Installed extensions. Old versions sometimes linger next to new ones.",
            neededBy: "Your editor setup.", restore: "Reinstall from the Extensions view."
        ),
        CleanupItem(
            id: "jetbrains.caches", name: "JetBrains IDE caches", category: .editors, safety: .safe,
            paths: ["~/Library/Caches/JetBrains"],
            what: "Indexes for IntelliJ, PyCharm, WebStorm… One folder per product **version**, so old versions are dead weight.",
            neededBy: "Rebuilt on the next launch.", restore: "Automatic."
        ),
        CleanupItem(
            id: "jetbrains.support", name: "JetBrains settings, plugins & Toolbox apps", category: .editors, safety: .caution,
            paths: ["~/Library/Application Support/JetBrains"],
            what: "Settings/plugins per IDE version and, if you use Toolbox, the IDEs themselves (`Toolbox/apps`).",
            neededBy: "JetBrains IDEs.", restore: "Reinstall via Toolbox."
        ),
        CleanupItem(
            id: "jetbrains.logs", name: "JetBrains logs", category: .editors, safety: .safe,
            paths: ["~/Library/Logs/JetBrains"], what: "IDE logs.", neededBy: "Nothing.", restore: "Not needed."
        ),
    ]

    // MARK: System

    static let system: [CleanupItem] = [
        CleanupItem(
            id: "sys.logs", name: "User logs & crash reports", category: .system, safety: .safe,
            paths: ["~/Library/Logs"],
            what: "Log files and crash reports from all apps.", neededBy: "Only for debugging.", restore: "Not needed.",
            mode: .contents
        ),
        CleanupItem(
            id: "sys.iosbackups", name: "iPhone / iPad backups", category: .system, safety: .caution,
            paths: ["~/Library/Application Support/MobileSync/Backup/*"],
            what: "Local device backups made by Finder. Each can be 5–100+ GB. Needs Full Disk Access to measure.",
            neededBy: "Restoring a device.",
            restore: "**Cannot be re-downloaded.** Delete only if you use iCloud Backup or no longer need it (Finder › your iPhone › Manage Backups)."
        ),
        CleanupItem(
            id: "sys.iosupdates", name: "Downloaded iOS firmware", category: .system, safety: .safe,
            paths: ["~/Library/iTunes/{iPhone,iPad} Software Updates"],
            what: "iOS restore images downloaded by Finder/iTunes.", neededBy: "Nothing.", restore: "Downloaded when needed."
        ),
        CleanupItem(
            id: "sys.installers", name: "Installers & archives in Downloads", category: .system, safety: .caution,
            paths: ["~/Downloads/*.{dmg,pkg,zip,iso,xip,tar,gz,tgz,7z,rar}"],
            what: "Disk images, installers and archives in Downloads. Usually not needed after installing.",
            neededBy: "Nothing once installed/extracted.", restore: "Download again from the source."
        ),
        CleanupItem(
            id: "sys.maildownloads", name: "Mail attachments cache", category: .system, safety: .safe,
            paths: ["~/Library/Containers/com.apple.mail/Data/Library/Mail Downloads"],
            what: "Attachments you opened from Mail.", neededBy: "Nothing. They stay in Mail.", restore: "Automatic."
        ),
    ]
}

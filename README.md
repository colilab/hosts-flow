<p align="center">
  <img src="HostFlow/Resources/AppIcon.icon/Assets/hostflow.svg" width="128" height="128" alt="Host Flow app icon" />
</p>

<h1 align="center">Host Flow</h1>

<p align="center">
  A native macOS app for developers and sysadmins who want to manage virtual hosts quickly and cleanly. Inspired by iHosts, it lets you create host profiles that can be activated or deactivated individually or in combination, writing the result directly to <code>/etc/hosts</code>.
</p>

![Swift](https://img.shields.io/badge/Swift-5.9-F54A2A?logo=swift&logoColor=white)
![SwiftUI](https://img.shields.io/badge/SwiftUI-blue?logo=apple&logoColor=white)
![macOS](https://img.shields.io/badge/macOS-14.0%2B-000000?logo=apple&logoColor=white)
![Xcode](https://img.shields.io/badge/Xcode-15%2B-147EFB?logo=xcode&logoColor=white)
![XcodeGen](https://img.shields.io/badge/XcodeGen-project.yml-blueviolet?logo=yaml&logoColor=white)
![License](https://img.shields.io/badge/license-AGPL--3.0-blue)

---

## 📦 Install

### Homebrew (recommended)

```bash
brew install --cask colilab/tap/hostflow
```

### Direct download (DMG)

1. Download the latest DMG from the [Releases page](https://github.com/colilab/hosts-flow/releases/latest).
2. Open the DMG and drag **Host Flow** into the `/Applications/` folder.
3. The first launch will be blocked by Gatekeeper. Launch this command:

   ```bash
   xattr -dr com.apple.quarantine /Applications/HostFlow.app
   ```

   Then open the app normally from Launchpad or `/Applications/`.

>

---

## 🐧 Linux version

If you're on Linux, see the GTK4/libadwaita version: [colilab/host-flow-gtk](https://github.com/colilab/host-flow-gtk). The two apps share the same `/etc/hosts` block format and can coexist on a system that boots both OSes.

---

## ✨ Features

- 🗂 **Profiles** — create, rename, duplicate, reorder and delete named groups of host records (e.g. "Staging", "Production"). Multiple profiles can be active at the same time. A read-only **Default** profile mirrors the macOS system entries; duplicate it to edit a copy.
- 📋 **Host Records** — each profile holds a list of IP + hostname entries with per-record enable/disable toggles, search, sorting, an edit sheet, and drag & drop between profiles.
- 🔔 **Menu Bar** — quick profile toggle from the macOS status bar menu without opening the main window.
- 📥 **Import / Export** — import a hosts file as a new profile, export a profile as hosts text, export and import all profiles as a JSON archive.
- 🧭 **First-run setup** — on a fresh install, custom records already in `/etc/hosts` can be adopted into an editable profile.
- ⚙️ **Settings** — launch at login, app language (System / English / Italian), appearance (System / Light / Dark), install or uninstall of the system component that writes `/etc/hosts`, and a reset of the managed block.

> ℹ️ **Menu bar app behavior** — Host Flow runs as a status bar accessory (`LSUIElement = true`). This is intentional: it keeps the app lightweight and discreet, with no Dock icon and no system menu bar (Apple menu / app name menu / File / Edit / Window / Help) shown when the main window is in focus. All actions are reachable from the status bar menu and from the in-app UI; standard shortcuts like `⌘Q` (quit) and `⌘,` (settings) still work while the window is focused.

---

## 🔄 Updates

Host Flow keeps itself up to date with [Sparkle](https://sparkle-project.org).

- **Manual check** — _Settings → Info → Check for Updates_, or the same item in the menu-bar menu, asks the update server immediately.
- **Automatic check** — on by default, a background check runs about once a week. Toggle it off in _Settings → Info → Automatically check for updates_.
- **You stay in control** — when a new version is found Host Flow shows a prompt with the release notes; the update is applied only if you accept. Updates are installed without asking only if you tick _Automatically download and install updates in the future_ in that prompt.
- **Where updates come from** — released builds are published as signed DMGs on the project's [GitHub Releases](https://github.com/colilab/hosts-flow/releases) and verified with a dedicated EdDSA key before installation.
- **Stable only** — only stable `MAJOR.MINOR.PATCH` releases are offered. Pre-release builds (`develop` / `quality` channels) are never proposed as updates.

---

## 🛠 Tech Stack

| Layer              | Technology                                                                                          |
| ------------------ | --------------------------------------------------------------------------------------------------- |
| Language           | ![Swift](https://img.shields.io/badge/Swift-5.9-F54A2A?logo=swift&logoColor=white)                  |
| UI                 | ![SwiftUI](https://img.shields.io/badge/SwiftUI-Native_macOS-blue?logo=apple&logoColor=white)       |
| Persistence        | ![SwiftData](https://img.shields.io/badge/SwiftData-purple?logo=apple&logoColor=white)              |
| State              | `@Observable` stores + SwiftData                                                                    |
| Project generation | ![XcodeGen](https://img.shields.io/badge/XcodeGen-project.yml-blueviolet?logo=yaml&logoColor=white) |
| Minimum target     | ![macOS](https://img.shields.io/badge/macOS-14.0%2B-000000?logo=apple&logoColor=white)              |

The app is not sandboxed: `/etc/hosts` is owned by root, so every write goes through a small privileged helper (a launchd daemon installed with administrator approval) over XPC. During normal use only the block delimited by `# --- Host Flow Start ---` / `# --- Host Flow End ---` is rewritten; the only exception is the first-run setup, which moves the custom records it adopts from outside the block into it.

---

## 📋 Requirements

- 🍎 macOS 14.0 or later
- 🔨 Xcode 15 or later
- ⚡️ [XcodeGen](https://github.com/yonaskolb/XcodeGen) (only needed to regenerate `HostFlow.xcodeproj` after editing `project.yml`)

---

## 🚀 Running Locally

```bash
# 1. Clone the repository
git clone git@github.com:colilab/hosts-flow.git
cd hosts-flow

# 2. (Optional) Regenerate the Xcode project if you modified project.yml
brew install xcodegen   # skip if already installed
cd HostFlow
xcodegen generate

# 3. Open the project in Xcode
open HostFlow.xcodeproj
```

Then press **⌘R** in Xcode to build and run.

> ⚠️ **Note:** the first time Host Flow needs to write `/etc/hosts` it asks to install its system component, and macOS asks for the administrator password. This is required for the app to apply any profile changes; the component can be installed or removed later from Settings.

---

## 📁 Project Structure

```
HostFlow/
├── App/            # 🚀 App entry point and root ContentView
├── Models/         # 🗃 SwiftData models (Profile, HostRecord)
├── Stores/         # 📦 Observable state (ProfileStore, AppSettings, UpdaterStore)
├── Views/
│   ├── Sidebar/         # 📂 Profile list
│   ├── ProfileDetail/   # 📋 Host records table
│   ├── MenuBar/         # 🔔 Status bar menu
│   ├── Onboarding/      # 🧭 First-run setup and helper install sheets
│   └── Settings/        # ⚙️ Settings scene
├── Helpers/        # 🔧 Hosts file read/write, XPC client, import/export, validator
├── Helper/         # 🔐 Privileged helper daemon (separate target)
├── Shared/         # 🔗 XPC protocol shared by app and helper
└── Resources/      # 🎨 Assets, Info.plist, string catalogs (en, it)
```

---

## 📄 License

Released under the **GNU Affero General Public License v3.0 or later** — see [LICENSE](LICENSE).

Copyright © 2026 Colilab. All rights reserved.

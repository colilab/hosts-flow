# Conventions

## SwiftUI and state

- **Build the UI with native SwiftUI components (`NavigationSplitView`, `List`, `Table`, `Form`, `Toggle`, `Picker`, sheets, `MenuBarExtra`, `Settings`), drop to AppKit only for what SwiftUI lacks (open and save panels, pasteboard) and add no third-party UI framework** — Host Flow follows the Apple HIG and must look and behave like a native macOS app.
- **Shared state lives in `@Observable` classes, never in `ObservableObject`** — the stores are injected with `.environment(_:)` and read with `@Environment(Type.self)`, which work only with Observation types.
- **Every scene root in `HostFlowApp` gets the same `ModelContainer`, the stores its views read through `.environment(_:)`, the app locale and the colour scheme** — a view reading `@Environment(ProfileStore.self)` crashes when the store was not injected, and a separate container would not see the changes made in the other scenes.
- **Views reach SwiftData through `@Query` and `@Environment(\.modelContext)` and pass that context to the `ProfileStore` methods** — `ProfileStore` keeps no context of its own, so the window, the menu bar and Settings all work on the one shared container.

## Design

- **Colours are semantic (`.primary`, `.secondary`, `.tint`, `Color.accentColor`, `Color(nsColor:)` system colours, materials); plain `.red`, `.orange` and `.green` are used only for status signals (error, warning, success) and `.red` as the tint of a destructive button** — semantic colours follow the HIG and adapt to Light and Dark mode and to the user's accent colour.
- **Fonts are semantic text styles (`.body`, `.callout`, `.caption`, `.headline`, …), with `.system(<style>, design: .monospaced)` for IPs, hostnames and code samples, never a fixed point size** — text styles follow the HIG type scale and stay consistent with the native controls around them.
- **Icons are SF Symbols (`Image(systemName:)`, `systemImage:`); the only custom image is the `MenuBarIcon` symbol set in `HostFlow/Resources/Assets.xcassets`** — SF Symbols are the native macOS iconography of the HIG and scale and tint with the text around them.

## Localization

- **Every user-facing string of the app is a dot-notation key (`profile.detail.toggle.active`) in `HostFlow/Resources/Localizable.xcstrings` with a real `en` (source) and `it` translation, and every Info.plist text goes in `HostFlow/Resources/InfoPlist.xcstrings`** — the app ships in English and Italian with a language picker in Settings, so a literal string shows up untranslated.
- **A string composed in code is resolved with `AppLocalization.string` / `AppLocalization.format` (in a view, passing `@Environment(\.locale)`), never with `String(localized:)` or `NSLocalizedString`** — those follow the language of macOS and ignore the language picked in Settings.
- **An example value that is the same in every language (an IP, a hostname placeholder) is `Text(verbatim:)`** — a literal passed to `Text` becomes a catalog key with nothing to translate.

## Writing /etc/hosts

- **After changing a `Profile` or a `HostRecord` that can reach `/etc/hosts` (a profile's name included, since it heads its section of the managed block), call `store.scheduleWrite(context:)` or go through a `ProfileStore` method that already does (`reorder`, `deleteProfile`, `moveRecords`, `toggleProfile`)** — only `ProfileStore` rewrites `/etc/hosts`, so a change without it never reaches the file.
- **A failed `/etc/hosts` write is caught by `ProfileStore` into `lastWriteError`, which `ContentView` shows in a native alert; never swallow it with `try?` or a log line** — a silent failure leaves `/etc/hosts` out of sync without the user knowing.
- **Before a write check the helper with `HelperInstaller.refreshStatus()` (a file check); `refreshStatusVerified()` spawns `launchctl print` and belongs only to Settings, to the end of an install and to the diagnosis of a write that already failed** — the write path runs after every change, and a subprocess there delays every write.

## Privileged helper

- **The helper exposes only `writeHosts(content:reply:)`** — every method of a daemon running as root is attack surface, so it does one thing only.
- **The helper never parses or validates the content: the app builds the whole file and validates IPs and hostnames with `HostValidator` before sending it** — the code that runs as root stays minimal.
- **Set mode `0644` and owner `root:wheel` on the temp file before renaming it onto `/etc/hosts`, and swap it in with `replaceItemAt` and the `.usingNewMetadataOnly` option** — the published file is never, even for an instant, mode `0600` or owned by a user, and with its default options `replaceItemAt` copies the old file's metadata over the temp file's.
- **Use public API only, no SPI or private API (such as `NSXPCConnection.auditToken` or `xpc_connection_get_audit_token`)** — private API is fragile across major macOS releases.
- **Values from bundle resources (`Info.plist`, the string catalogs, assets) are display-only and never drive paths, shell commands, URLs, AppleScript input or authorization; such constants live in Swift source** — the helper hashes only the executable, so whoever can write `Contents/Resources` or `Info.plist` still passes caller verification.
- **Change `HostFlow/Helper/CallerVerification.swift` and `Scripts/macho-region-hash.py` together** — the hash the daemon computes at runtime must equal the one the build writes into the manifest, or every Release caller is rejected.
- **The helper's public key lives only in `HostFlow/Helper/AuthorizedKeys.swift`** — compiled into the root-owned daemon it cannot be swapped without root, unlike a key read from a file or a resource.
- **The `#if DEBUG` bypass in `CallerVerification.verify()` stays DEBUG-only, and only Release builds made by `Scripts/build-release.sh` are distributed** — a Debug helper accepts any caller, so any process could rewrite `/etc/hosts` as root.
- **A change under `HostFlow/Helper/` or `HostFlow/Shared/` keeps working with the helper already installed, or its release tells users to reinstall the helper from Settings** — an app update never replaces the installed daemon (only Install in Settings or the helper onboarding sheet does), so the new app keeps talking to the old helper.
- **Await every subprocess (`osascript`, `launchctl`) through `Process.terminationHandler` and a continuation, never `waitUntilExit()` from UI code** — with the Xcode 27 SDK `View` is `@MainActor`, so a `Task {}` started in a view runs on the main actor and `waitUntilExit()` there freezes the app for as long as the administrator dialog is open.
- **Pass the privileged script to `osascript` as an `on run argv` argument, and do not rely on `with prompt`** — an argument is data, not AppleScript source, so it needs no escaping; macOS 27 ignores `with prompt` and always shows its own text.
- **Keep the app unsandboxed (`com.apple.security.app-sandbox: false` in `HostFlow/project.yml`)** — the helper install runs `osascript` with administrator privileges, which the sandbox blocks.

## XPC

- **XPC protocols and the constants both sides share live only in `HostFlow/Shared/`** — both targets compile that folder, so the wire contract stays in one place.
- **Every XPC method is `@objc` and replies through an `@escaping (Error?) -> Void` block, and `HostsXPCClient` wraps it as `async throws` with `withCheckedThrowingContinuation`** — XPC cannot bridge Swift `throws`.
- **Resume the continuation exactly once, through `ResumeOnce`** — both the proxy error handler and the reply can fire for the same call, and a checked continuation resumed twice traps.

## Project and build

- **`HostFlow/project.yml` is the source of truth: never edit `HostFlow.xcodeproj` by hand, run `xcodegen generate` in `HostFlow/` after adding, removing or renaming a file or changing a target, and commit the regenerated `project.pbxproj`** — the Xcode project is generated (and regenerated by `Scripts/build-release.sh`), so hand edits are lost and a file missing from it is not compiled.
- **A new resource file or a new source folder is added to the right target in `HostFlow/project.yml`** — the targets list their resources one by one and their source folders explicitly (the helper compiles only `Helper/` and `Shared/`).
- **Embed a `.plist` in the bundle with a `postBuildScripts` phase, as for the helper's launchd plist** — xcodegen silently drops `.plist` resource entries.

## Release and keys

- **Nothing modifies or re-signs the `.app` after `Scripts/sign-manifest.sh` (`create-dmg` runs without `--codesign`)** — the second codesign pass seals the manifest into the code signature, so any later change breaks `codesign --verify` and Sparkle rejects the update.
- **Never use the same key for the helper manifest and for Sparkle** — a compromise of the update key would then also forge root authorization for the helper.
- **Private keys never enter the repo: keep them outside the working tree (`.gitignore` excludes PEM files and `Scripts/keys/` only as a safety net)** — whoever holds the manifest key can authorize any binary to rewrite `/etc/hosts` as root.
- **Every public release raises `CURRENT_PROJECT_VERSION` in `HostFlow/project.yml` (`Scripts/full-release.sh` does it, the manual path must do it by hand)** — Sparkle compares it to decide whether a build is newer.

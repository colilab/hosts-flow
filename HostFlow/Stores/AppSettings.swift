import Foundation
import Observation
import ServiceManagement
import SwiftUI

enum AppearanceMode: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var labelKey: LocalizedStringKey {
        switch self {
        case .system: "settings.appearance.system"
        case .light:  "settings.appearance.light"
        case .dark:   "settings.appearance.dark"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light:  .light
        case .dark:   .dark
        }
    }
}

enum PreferredLanguage: String, CaseIterable, Identifiable {
    case system, en, it
    var id: String { rawValue }
    var labelKey: LocalizedStringKey {
        switch self {
        case .system: "settings.language.system"
        case .en:     "settings.language.en"
        case .it:     "settings.language.it"
        }
    }

    var locale: Locale? {
        switch self {
        case .system: nil
        case .en:     Locale(identifier: "en")
        case .it:     Locale(identifier: "it")
        }
    }

    /// The choice saved under the `preferredLanguage` preference, System when none is saved.
    static var saved: PreferredLanguage {
        UserDefaults.standard.string(forKey: "preferredLanguage").flatMap(PreferredLanguage.init(rawValue:)) ?? .system
    }
}

enum LaunchAtLoginAlert: Identifiable, Equatable {
    /// macOS refused the change: `enabling` tells turning on from turning off, `reason` is the text macOS gives.
    case changeFailed(enabling: Bool, reason: String)
    case requiresApproval

    var id: String {
        switch self {
        case .changeFailed: "changeFailed"
        case .requiresApproval:   "requiresApproval"
        }
    }

    /// The message of a refused change, in the app language; nil for the approval alert.
    func failureMessage(locale: Locale? = nil) -> String? {
        guard case .changeFailed(let enabling, let reason) = self else { return nil }
        let key = enabling ? "settings.launch_alert.failed.message" : "settings.launch_alert.disable_failed.message"
        return AppLocalization.format(key, locale: locale, reason)
    }
}

@Observable
final class AppSettings {

    var appearanceMode: AppearanceMode = .system {
        didSet { UserDefaults.standard.set(appearanceMode.rawValue, forKey: "appearanceMode") }
    }

    var preferredColorScheme: ColorScheme? { appearanceMode.colorScheme }

    var preferredLanguage: PreferredLanguage = .system {
        didSet { UserDefaults.standard.set(preferredLanguage.rawValue, forKey: "preferredLanguage") }
    }

    var resolvedLocale: Locale { preferredLanguage.locale ?? Locale.current }

    var launchAtLogin: Bool = false {
        didSet {
            guard !isSyncingLaunchAtLogin else { return }
            applyLaunchAtLogin()
        }
    }

    var launchAtLoginAlert: LaunchAtLoginAlert?

    private var isSyncingLaunchAtLogin = false

    let helperInstaller: HelperInstaller = .shared

    var helperStatus: HelperStatus { helperInstaller.status }

    init() {
        if let raw = UserDefaults.standard.string(forKey: "appearanceMode"),
           let mode = AppearanceMode(rawValue: raw) {
            appearanceMode = mode
        }
        preferredLanguage = PreferredLanguage.saved
        syncLaunchAtLoginFromSystem()
    }

    func syncLaunchAtLoginFromSystem() {
        isSyncingLaunchAtLogin = true
        defer { isSyncingLaunchAtLogin = false }
        launchAtLogin = (SMAppService.mainApp.status == .enabled)
    }

    private func applyLaunchAtLogin() {
        do {
            if launchAtLogin {
                try SMAppService.mainApp.register()
                if SMAppService.mainApp.status == .requiresApproval {
                    launchAtLoginAlert = .requiresApproval
                }
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            launchAtLoginAlert = .changeFailed(enabling: launchAtLogin, reason: error.localizedDescription)
        }
        syncLaunchAtLoginFromSystem()
    }
}

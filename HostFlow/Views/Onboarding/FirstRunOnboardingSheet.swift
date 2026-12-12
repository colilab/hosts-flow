import SwiftUI
import SwiftData
import AppKit
import UniformTypeIdentifiers

enum FirstRunOnboardingStep {
    case welcome
    case preview
}

enum FirstRunOnboardingOutcome {
    case dismissed
    case importedFromJSON(ImportJSONResult, ImportMode)
}

struct FirstRunOnboardingSheet: View {
    @Environment(\.locale) private var locale

    let hosts: ClassifiedHosts
    let onComplete: (FirstRunOnboardingOutcome) -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(ProfileStore.self) private var store
    @Query private var profiles: [Profile]

    @State private var step: FirstRunOnboardingStep = .welcome
    @State private var profileName: String = ""
    @State private var importJSONResult: ImportJSONResult?
    @State private var importJSONError: String?
    @State private var showStartEmptyConfirm = false

    var body: some View {
        Group {
            switch step {
            case .welcome:
                FirstRunWelcomeView(
                    customCount: hosts.custom.count,
                    onContinue: {
                        profileName = AppLocalization.string("onboarding.first_run.profile.imported.default_name", locale: locale)
                        step = .preview
                    },
                    onImportJSON: { startImportJSON() },
                    onStartEmpty: { showStartEmptyConfirm = true }
                )
            case .preview:
                FirstRunPreviewView(
                    customs: hosts.custom,
                    systemEntries: hosts.system,
                    existingNames: profiles.map(\.name),
                    profileName: $profileName,
                    onBack: { step = .welcome },
                    onApply: { applyImport() }
                )
            }
        }
        .frame(width: 560, height: 560)
        .alert(
            "onboarding.first_run.start_empty.confirm.title",
            isPresented: $showStartEmptyConfirm
        ) {
            Button("common.button.cancel", role: .cancel) {}
            Button("onboarding.first_run.start_empty.confirm.button", role: .destructive) {
                store.markFirstRunOnboardingCompleted()
                onComplete(.dismissed)
            }
        } message: {
            Text("onboarding.first_run.start_empty.confirm.message")
        }
        .alert(
            "settings.advanced.import.error.title",
            isPresented: Binding(
                get: { importJSONError != nil },
                set: { if !$0 { importJSONError = nil } }
            ),
            presenting: importJSONError
        ) { _ in
            Button("common.button.ok", role: .cancel) {}
        } message: { message in
            Text(message)
        }
        .sheet(item: $importJSONResult) { result in
            ImportJSONSheet(
                result: result,
                userProfileCount: 0
            ) { mode in
                store.applyImport(result.payload, mode: mode, context: modelContext)
                store.markFirstRunOnboardingCompleted()
                onComplete(.importedFromJSON(result, mode))
            }
        }
    }

    private func applyImport() {
        store.completeOnboardingImporting(
            customs: hosts.custom,
            profileName: profileName,
            context: modelContext
        )
        onComplete(.dismissed)
    }

    private func startImportJSON() {
        let panel = NSOpenPanel()
        panel.title = AppLocalization.string("settings.advanced.import.json.panel.title", locale: locale)
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            do {
                importJSONResult = try ImportJSONService.parseFile(at: url)
            } catch {
                importJSONError = error.localizedDescription
            }
        }
    }
}

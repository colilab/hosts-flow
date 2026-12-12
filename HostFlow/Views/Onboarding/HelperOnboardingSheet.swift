import SwiftUI

struct HelperOnboardingSheet: View {
    let installer: HelperInstaller
    let prompt: HelperPrompt
    let onDismiss: (Bool) -> Void

    @State private var isInstalling = false
    @State private var errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(systemName: "lock.shield")
                    .font(.largeTitle)
                    .foregroundStyle(.tint)
                Text(title)
                    .font(.title3)
                    .fontWeight(.semibold)
            }

            Text(description)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if let errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer()

            HStack {
                Spacer()
                if isInstalling { ProgressView().controlSize(.small) }

                Button("common.button.cancel") {
                    onDismiss(false)
                }
                .keyboardShortcut(.cancelAction)
                .disabled(isInstalling)

                Button(actionTitle) {
                    runInstall()
                }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
                .disabled(isInstalling)
            }
        }
        .padding(24)
        .frame(width: 480)
        .frame(minHeight: 220)
    }

    private var title: LocalizedStringKey {
        switch prompt {
        case .install: "onboarding.helper.title"
        case .update: "onboarding.helper.update.title"
        }
    }

    private var description: LocalizedStringKey {
        switch prompt {
        case .install: "onboarding.helper.description"
        case .update: "onboarding.helper.update.description"
        }
    }

    private var actionTitle: LocalizedStringKey {
        switch prompt {
        case .install: "common.button.install"
        case .update: "common.button.update"
        }
    }

    private func runInstall() {
        isInstalling = true
        errorMessage = nil
        Task {
            defer { isInstalling = false }
            do {
                try await installer.install()
                onDismiss(true)
            } catch {
                errorMessage = (error as NSError).localizedDescription
            }
        }
    }
}

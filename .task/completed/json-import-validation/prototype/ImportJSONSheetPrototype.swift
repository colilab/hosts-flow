// PROTOTYPE — throwaway, delete after review (task json-import-validation).
// Question: how the "Import profiles from JSON" sheet shows pluralized counts and skipped invalid records.
// Texts are literal on purpose: the real sheet will use localized keys.
#if DEBUG
import SwiftUI

struct PrototypeImportJSONSheet: View {

    let profiles: Int
    let records: Int
    let skipped: Int

    @State private var mode = 0

    private var countText: String {
        "\(profiles) \(profiles == 1 ? "profile" : "profiles"), \(records) \(records == 1 ? "record" : "records")"
    }

    private var skippedText: String {
        "\(skipped) invalid \(skipped == 1 ? "record" : "records") will be skipped"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Import profiles from JSON")
                .font(.headline)

            VStack(alignment: .leading, spacing: 4) {
                Text(countText)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                if skipped > 0 {
                    Label(skippedText, systemImage: "exclamationmark.triangle.fill")
                        .font(.callout)
                        .foregroundStyle(.orange)
                }
            }

            Picker("Mode", selection: $mode) {
                Text("Merge").tag(0)
                Text("Replace").tag(1)
            }
            .pickerStyle(.segmented)

            Text("Imported profiles are added after the existing ones. Profiles with the same name get a suffix.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                Spacer()
                Button("Cancel", role: .cancel) {}
                Button("Import") {}
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(24)
        .frame(width: 420)
    }
}

#Preview("A · clean, plural") { PrototypeImportJSONSheet(profiles: 2, records: 5, skipped: 0) }
#Preview("B · clean, singular") { PrototypeImportJSONSheet(profiles: 1, records: 1, skipped: 0) }
#Preview("C · 2 skipped") { PrototypeImportJSONSheet(profiles: 1, records: 3, skipped: 2) }
#Preview("D · 1 skipped") { PrototypeImportJSONSheet(profiles: 1, records: 1, skipped: 1) }
#endif

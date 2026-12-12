import SwiftUI

struct AddRecordSheet: View {

    private enum Field: Hashable {
        case ip
        case hostname
    }

    let profile: Profile
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(ProfileStore.self) private var store

    @State private var ip = ""
    @State private var hostname = ""
    @FocusState private var focusedField: Field?

    private var validationError: ValidationError? {
        HostValidator.validateRecord(ip: ip, hostname: hostname)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("record.add.title")
                .font(.headline)

            Form {
                TextField("record.field.ip.label", text: $ip, prompt: Text(verbatim: "127.0.0.1"))
                    .fontDesign(.monospaced)
                    .focused($focusedField, equals: .ip)
                TextField("record.field.hostname.label", text: $hostname, prompt: Text(verbatim: "example.local"))
                    .fontDesign(.monospaced)
                    .focused($focusedField, equals: .hostname)
            }
            .formStyle(.grouped)

            if let error = validationError, !ip.isEmpty || !hostname.isEmpty {
                Text(error.errorDescription ?? "")
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            HStack {
                Spacer()
                Button("common.button.cancel", role: .cancel) { dismiss() }
                Button("common.button.add") {
                    let trimmedIP = ip.trimmingCharacters(in: .whitespaces)
                    let trimmedHost = hostname.trimmingCharacters(in: .whitespaces)
                    let record = HostRecord(ip: trimmedIP, hostname: trimmedHost, profile: profile)
                    context.insert(record)
                    try? context.save()
                    store.scheduleWrite(context: context)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .disabled(validationError != nil)
            }
        }
        .padding(20)
        .frame(width: 360)
        .onAppear { focusedField = .ip }
    }
}

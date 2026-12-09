import SwiftUI
import SwiftData

/// Settings > Import from specific app > Hevy. The user pastes a Hevy API key (Hevy Pro).
/// The key is used for this import only and is not saved.
struct HevyRoutineImportView: View {
    @Environment(\.modelContext) private var context
    @State private var apiKey = ""
    @State private var working = false
    @State private var message: String?

    var body: some View {
        Form {
            Section {
                SecureField("Hevy API key", text: $apiKey)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                PasteButton(payloadType: String.self) { strings in
                    if let key = strings.first { apiKey = key }
                }
            } footer: {
                Text("Needs Hevy Pro. Get your key at hevy.com > Settings > Developer. The key is used once and not saved.")
            }
            Section {
                Button {
                    Task { await runImport() }
                } label: {
                    HStack {
                        Text("Import routines")
                        if working { Spacer(); ProgressView() }
                    }
                }
                .disabled(apiKey.trimmingCharacters(in: .whitespaces).isEmpty || working)
            }
        }
        .navigationTitle("Hevy")
        .alert("Import", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK") {}
        } message: {
            Text(message ?? "")
        }
    }

    private func runImport() async {
        working = true
        defer { working = false }
        do {
            let routines = try await HevyRoutineImporter.fetchRoutines(apiKey: apiKey)
            message = HevyRoutineImporter.save(routines, into: context).message
            apiKey = ""
        } catch {
            message = error.localizedDescription
        }
    }
}

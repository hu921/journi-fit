import SwiftUI

/// Settings > Import from specific app. One row per app. Only Hevy for now.
struct AppImportListView: View {
    var body: some View {
        List {
            Section {
                NavigationLink { HevyRoutineImportView() } label: {
                    Label("Hevy", systemImage: "dumbbell")
                }
            } footer: {
                Text("More apps later.")
            }
        }
        .navigationTitle("Import from app")
    }
}

import ComposableArchitecture
import SwiftUI

/// Detail screen for one cat: editable name/stats plus every sighting photographed of it.
struct CatDetailView: View {
    @Bindable var store: StoreOf<CatDetailFeature>

    /// The sighting a pending long-press deletion refers to; drives the confirmation dialog.
    @State private var sightingPendingDeletion: Sighting?

    /// User preference (from Settings) for whether each sighting shows its location.
    @AppStorage("showSightingLocation") private var showSightingLocation = true

    var body: some View {
        Form {
            Section {
                SightingImage(fileName: store.cat.coverPhotoFileName)
                    .frame(height: 220)
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }

            Section("Profile") {
                TextField("Name", text: $store.cat.name)
                TextField("Breed", text: $store.cat.breed)
            }

            Section("Stats") {
                StatEditorView(stats: $store.cat.stats, catalogueKind: store.catalogueKind)
                    .padding(.vertical, 4)
            }

            Section("Sightings (\(store.cat.sightingCount))") {
                ForEach(store.cat.sightingsByRecency) { sighting in
                    SightingRow(
                        sighting: sighting,
                        showLocation: showSightingLocation,
                        placeName: Binding(
                            get: { sighting.placeName ?? "" },
                            set: { store.send(.setSightingPlaceName(sighting.id, $0)) }
                        )
                    )
                    .contentShape(Rectangle())
                    .onLongPressGesture { sightingPendingDeletion = sighting }
                    .swipeActions {
                        Button(role: .destructive) {
                            store.send(.deleteSightingButtonTapped(sighting.id))
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .listRowBackground(Theme.surface)
        .navigationTitle(store.cat.name)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .confirmationDialog(
            "Delete this sighting?",
            isPresented: Binding(
                get: { sightingPendingDeletion != nil },
                set: { if !$0 { sightingPendingDeletion = nil } }
            ),
            titleVisibility: .visible,
            presenting: sightingPendingDeletion
        ) { sighting in
            Button("Delete", role: .destructive) {
                store.send(.deleteSightingButtonTapped(sighting.id))
            }
            Button("Cancel", role: .cancel) {}
        } message: { sighting in
            Text("This removes the sighting from \(sighting.date.formatted(date: .abbreviated, time: .shortened)). This can't be undone.")
        }
    }
}

/// A single sighting row: thumbnail, date, notes, and an editable, friendly place name.
private struct SightingRow: View {
    let sighting: Sighting
    let showLocation: Bool
    @Binding var placeName: String

    var body: some View {
        HStack(spacing: 12) {
            SightingImage(fileName: sighting.photoFileName)
                .frame(width: 56, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text(sighting.date.formatted(date: .abbreviated, time: .shortened))
                    .font(.subheadline)
                if !sighting.notes.isEmpty {
                    Text(sighting.notes)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if showLocation {
                    locationField
                }
            }
        }
    }

    private var locationField: some View {
        HStack(spacing: 4) {
            Image(systemName: "mappin.and.ellipse")
                .font(.caption)
                .foregroundStyle(.secondary)
            TextField("Add a place name", text: $placeName)
                .font(.caption)
                .textFieldStyle(.plain)
        }
    }
}

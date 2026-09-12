import ComposableArchitecture
import SwiftUI

/// Detail screen for one animal: editable name/stats plus every sighting photographed of it.
struct AnimalDetailView: View {
    @Bindable var store: StoreOf<AnimalDetailFeature>
    @Environment(\.dismiss) private var dismiss

    /// The sighting a pending long-press deletion refers to; drives the confirmation dialog.
    @State private var sightingPendingDeletion: Sighting?

    /// User preference (from Settings) for whether each sighting shows its location.
    @AppStorage("showSightingLocation") private var showSightingLocation = true

    var body: some View {
        VStack(spacing: 0) {
            detailHeader

            Form {
                Section {
                    SightingImage(fileName: store.animal.coverPhotoFileName)
                        .frame(height: 220)
                        .frame(maxWidth: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }

                Section {
                    TextField("Name", text: $store.animal.name)
                    TextField("Breed", text: $store.animal.breed)
                } header: {
                    Text("Profile")
                        .font(.catalogueHeadline)
                }

                Section {
                    StatEditorView(stats: $store.animal.stats, catalogueKind: store.catalogueKind)
                        .padding(.vertical, 4)
                } header: {
                    Text("Stats")
                        .font(.catalogueHeadline)
                }

                Section {
                    ForEach(store.animal.sightingsByRecency) { sighting in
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
                } header: {
                    Text("Sightings (\(store.animal.sightingCount))")
                        .font(.catalogueHeadline)
                }
            }
            .scrollContentBackground(.hidden)
            .listRowBackground(Theme.surface)
        }
        .background(Theme.background)
        .navigationTitle("")
        #if os(iOS)
        .toolbar(.hidden, for: .navigationBar)
        #endif
        .font(.catalogueBody)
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

    private var detailHeader: some View {
        HStack(spacing: 12) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(Theme.primaryText)
                    .frame(width: 44, height: 44)
                    .background(.regularMaterial, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Back")

            Text(store.animal.name)
                .font(.catalogueHeadline)
                .foregroundStyle(Theme.primaryText)
                .lineLimit(1)
                .frame(maxWidth: .infinity)

            Color.clear
                .frame(width: 44, height: 44)
        }
        .padding(.horizontal, 18)
        .padding(.top, 12)
        .padding(.bottom, 14)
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
                    .font(.catalogueSubheadline)
                if !sighting.notes.isEmpty {
                    Text(sighting.notes)
                        .font(.catalogueCaption)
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
                .font(.catalogueCaption)
                .textFieldStyle(.plain)
        }
    }
}

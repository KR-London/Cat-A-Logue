import ComposableArchitecture
import SwiftUI

/// Detail screen for one cat: editable name/stats plus every sighting photographed of it.
struct CatDetailView: View {
    @Bindable var store: StoreOf<CatDetailFeature>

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
                    SightingRow(sighting: sighting)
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
        .navigationTitle(store.cat.name)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }
}

/// A single sighting row: thumbnail, date, and location if known.
private struct SightingRow: View {
    let sighting: Sighting

    var body: some View {
        HStack(spacing: 12) {
            SightingImage(fileName: sighting.photoFileName)
                .frame(width: 56, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(sighting.date.formatted(date: .abbreviated, time: .shortened))
                    .font(.subheadline)
                if !sighting.notes.isEmpty {
                    Text(sighting.notes)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let coordinate = sighting.coordinate {
                    Label(
                        String(format: "%.4f, %.4f", coordinate.latitude, coordinate.longitude),
                        systemImage: "mappin.and.ellipse"
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                } else {
                    Text("Location unknown")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

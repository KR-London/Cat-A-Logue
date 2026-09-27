import ComposableArchitecture
import SwiftUI

/// The "new sighting" sheet: shows the captured photo, the app's match suggestion, and lets the
/// user confirm an existing animal or create a new one before saving.
struct CaptureView: View {
    @Bindable var store: StoreOf<CaptureFeature>

    @State private var isShowingFullScreenPhoto = false

    var body: some View {
        NavigationStack {
            Form {
                photoSection
                if store.isAnalyzing {
                    analyzingSection
                } else {
                    classificationSection
                    if store.showCatalogueMismatchWarning { catalogueMismatchSection }
                    if !store.isRejected { matchSection }
                    if !store.isRejected {
                        if store.selection == .newAnimal { newAnimalSection }
                        notesSection
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .listRowBackground(Theme.surface)
            .navigationTitle("")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("New Sighting")
                        .font(.catalogueHeadline)
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        store.send(.cancelButtonTapped)
                    } label: {
                        Text("Cancel")
                            .font(.catalogueHeadline)
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        store.send(.saveButtonTapped)
                    } label: {
                        Text("Save")
                            .font(.catalogueHeadline)
                    }
                        .disabled(!store.canSave)
                }
            }
            .task { await store.send(.task).finish() }
        }
        .font(.catalogueBody)
        .fullScreenCover(isPresented: $isShowingFullScreenPhoto) {
            FullScreenPhotoView(imageData: store.imageData)
        }
    }

    private var photoSection: some View {
        Section {
            if let image = Image(animalPhotoData: store.imageData) {
                Button {
                    isShowingFullScreenPhoto = true
                } label: {
                    image
                        .resizable()
                        .scaledToFill()
                        .frame(height: 220)
                        .frame(maxWidth: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Open captured photo")
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
        }
    }

    private var analyzingSection: some View {
        Section {
            HStack(spacing: 12) {
                ProgressView()
                Text("Analysing photo…")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var catalogueMismatchSection: some View {
        Section {
            Label("This looks like a \(store.selectedCatalogueKind.singularName), so it will be saved to \(store.selectedCatalogueKind.title).", systemImage: "arrow.triangle.branch")
                .foregroundStyle(.orange)
                .font(.catalogueFootnote)
        }
    }

    private var classificationSection: some View {
        Section {
            if let classification = store.classification {
                Text("Best guess: \(classification.catalogueKind.singularName) — \(classification.confidence.formatted(.percent.precision(.fractionLength(0)))) confidence")
                    .font(.catalogueFootnote)
                    .foregroundStyle(.secondary)
            } else if store.analysisFailed {
                Label("Couldn't analyse this photo on this device. Pick a catalogue below and add it manually.", systemImage: "exclamationmark.triangle")
                    .font(.catalogueFootnote)
                    .foregroundStyle(.secondary)
            } else {
                Text("No confident animal match")
                    .font(.catalogueFootnote)
                    .foregroundStyle(.secondary)
            }

            if store.needsClassificationReview {
                Toggle("Reject this photo", isOn: $store.isRejected.sending(\.rejectClassificationChanged))
                if !store.isRejected {
                    Picker("Save to", selection: $store.selectedCatalogueKind.sending(\.selectCatalogueKind)) {
                        ForEach(CatalogueKind.allCases) { kind in
                            Text(kind.title).tag(kind)
                        }
                    }
                }
            } else {
                Text(store.selectedCatalogueKind.title)
            }
        } header: {
            Text("Catalogue")
                .font(.catalogueHeadline)
        }
    }

    @ViewBuilder
    private var matchSection: some View {
        Section {
            if store.canMatchExistingAnimals {
                if let suggested = store.suggestedAnimal, let suggestion = store.suggestion {
                    Text("Looks like \(suggested.name) — \(Int(suggestion.confidence * 100))% match")
                        .font(.catalogueFootnote)
                        .foregroundStyle(.secondary)
                }

                ForEach(store.animals) { animal in
                    selectionRow(
                        title: animal.name,
                        subtitle: animal.id == store.suggestion?.animalID ? "Suggested" : nil,
                        isSelected: store.selection == .existingAnimal(animal.id)
                    ) {
                        store.send(.selectAnimal(.existingAnimal(animal.id)))
                    }
                }
            }

            selectionRow(
                title: "New \(store.selectedCatalogueKind.singularName)",
                subtitle: "Add this as a \(store.selectedCatalogueKind.singularName) you haven't catalogued yet",
                isSelected: store.selection == .newAnimal
            ) {
                store.send(.selectAnimal(.newAnimal))
            }
        } header: {
            Text("Which \(store.selectedCatalogueKind.singularName) is this?")
                .font(.catalogueHeadline)
        }
    }

    private var newAnimalSection: some View {
        Section {
            TextField("Name (e.g. Whiskers)", text: $store.draftName)
            TextField("Breed (optional)", text: $store.draftBreed)
            StatEditorView(stats: $store.draftStats, catalogueKind: store.selectedCatalogueKind)
                .padding(.vertical, 4)
        } header: {
            Text("New \(store.selectedCatalogueKind.singularName) details")
                .font(.catalogueHeadline)
        }
    }

    private var notesSection: some View {
        Section {
            TextEditor(text: $store.draftNotes)
                .frame(minHeight: 90)
        } header: {
            Text("Notes")
                .font(.catalogueHeadline)
        }
    }

    private func selectionRow(
        title: String,
        subtitle: String?,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).foregroundStyle(.primary)
                    if let subtitle {
                        Text(subtitle).font(.catalogueCaption).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.tint)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

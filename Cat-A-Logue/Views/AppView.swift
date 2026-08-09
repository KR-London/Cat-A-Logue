import ComposableArchitecture
import PhotosUI
import SwiftUI

#if canImport(UIKit)
import UIKit
#endif

/// Root view: the catalogue grid, a toolbar button to add a cat (camera or library), the capture
/// sheet, and navigation into per-cat detail screens.
struct AppView: View {
    @Bindable var store: StoreOf<AppFeature>

    @AppStorage("selectedCatalogueKind") private var selectedCatalogueKindRaw = CatalogueKind.cats.rawValue
    @AppStorage("matchingThreshold") private var matchingThreshold = 0.70
    @State private var showSourceDialog = false
    @State private var showLibrary = false
    @State private var showSettings = false
    @State private var photoItem: PhotosPickerItem?
    #if os(iOS)
    @State private var showCamera = false
    #endif

    var body: some View {
        NavigationStack(path: $store.scope(state: \.path, action: \.path)) {
            Group {
                if store.cats.isEmpty && !store.isLoading {
                    EmptyCatalogueView()
                } else {
                    CatalogueGridView(cats: store.cats)
                }
            }
            .navigationTitle(store.selectedCatalogueKind.title)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    catalogueMenu
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        addCatTapped()
                    } label: {
                        Label("Add cat", systemImage: "camera.fill")
                    }
                }
                ToolbarItem(placement: .secondaryAction) {
                    Button {
                        showSettings = true
                    } label: {
                        Label("Settings", systemImage: "gearshape")
                    }
                }
            }
        } destination: { store in
            switch store.case {
            case let .detail(detailStore):
                CatDetailView(store: detailStore)
            }
        }
        .task { await store.send(.task(selectedCatalogueKind)).finish() }
        .sheet(item: $store.scope(state: \.capture, action: \.capture)) { captureStore in
            CaptureView(store: captureStore)
        }
        .sheet(isPresented: $showSettings) {
            SettingsView(matchingThreshold: $matchingThreshold)
        }
        .confirmationDialog("Add a cat", isPresented: $showSourceDialog, titleVisibility: .visible) {
            #if os(iOS)
            if UIImagePickerController.isCameraAvailable {
                Button("Take Photo") { showCamera = true }
            }
            #endif
            Button("Choose from Library") { showLibrary = true }
            Button("Cancel", role: .cancel) {}
        }
        .photosPicker(isPresented: $showLibrary, selection: $photoItem, matching: .images)
        .onChange(of: photoItem) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self) {
                    store.send(.imageCaptured(data, matchThreshold: matchingThreshold))
                }
                photoItem = nil
            }
        }
        #if os(iOS)
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker { data in
                store.send(.imageCaptured(data, matchThreshold: matchingThreshold))
            }
            .ignoresSafeArea()
        }
        #endif
    }

    private var selectedCatalogueKind: CatalogueKind {
        CatalogueKind(rawValue: selectedCatalogueKindRaw) ?? .cats
    }

    private var catalogueMenu: some View {
        Menu {
            ForEach(CatalogueKind.allCases) { kind in
                Button {
                    selectedCatalogueKindRaw = kind.rawValue
                    store.send(.catalogueSelected(kind))
                } label: {
                    if kind == store.selectedCatalogueKind {
                        Label(kind.title, systemImage: "checkmark")
                    } else {
                        Text(kind.title)
                    }
                }
            }
        } label: {
            Label(store.selectedCatalogueKind.title, systemImage: "chevron.down")
                .labelStyle(.titleAndIcon)
        }
    }

    /// Offers camera + library on a device with a camera; goes straight to the library otherwise.
    private func addCatTapped() {
        #if os(iOS)
        if UIImagePickerController.isCameraAvailable {
            showSourceDialog = true
        } else {
            showLibrary = true
        }
        #else
        showLibrary = true
        #endif
    }
}

private struct SettingsView: View {
    @Binding var matchingThreshold: Double
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Matching") {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Similarity threshold")
                            Spacer()
                            Text(matchingThreshold.formatted(.percent.precision(.fractionLength(0))))
                                .foregroundStyle(.secondary)
                        }
                        Slider(value: $matchingThreshold, in: 0.5...0.95, step: 0.05)
                    }
                }
            }
            .navigationTitle("Settings")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

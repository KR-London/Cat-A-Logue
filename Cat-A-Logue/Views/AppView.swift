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

    @State private var showSourceDialog = false
    @State private var showLibrary = false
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
            .navigationTitle("Cat-A-Logue")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        addCatTapped()
                    } label: {
                        Label("Add cat", systemImage: "camera.fill")
                    }
                }
            }
        } destination: { store in
            switch store.case {
            case let .detail(detailStore):
                CatDetailView(store: detailStore)
            }
        }
        .task { await store.send(.task).finish() }
        .sheet(item: $store.scope(state: \.capture, action: \.capture)) { captureStore in
            CaptureView(store: captureStore)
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
                    store.send(.imageCaptured(data))
                }
                photoItem = nil
            }
        }
        #if os(iOS)
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker { data in store.send(.imageCaptured(data)) }
                .ignoresSafeArea()
        }
        #endif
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

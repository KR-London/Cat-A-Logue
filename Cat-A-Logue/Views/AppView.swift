import ComposableArchitecture
import PhotosUI
import SwiftUI

#if canImport(UIKit)
import UIKit
#endif

#if canImport(RevenueCatUI)
import RevenueCat
import RevenueCatUI
#endif

/// Root view: the catalogue grid, a toolbar button to add an animal (camera or library), the capture
/// sheet, and navigation into per-animal detail screens.
struct AppView: View {
    @Bindable var store: StoreOf<AppFeature>

    @AppStorage("selectedCatalogueKind") private var selectedCatalogueKindRaw = CatalogueKind.cats.rawValue
    @AppStorage("matchingThreshold") private var matchingThreshold = 0.70
    @AppStorage("showSightingLocation") private var showSightingLocation = true
    @State private var showSourceDialog = false
    @State private var showLibrary = false
    @State private var showSettings = false
    @State private var photoItem: PhotosPickerItem?
    #if os(iOS)
    @State private var showCamera = false
    #endif

    var body: some View {
        NavigationStack(path: $store.scope(state: \.path, action: \.path)) {
            VStack(alignment: .leading, spacing: 0) {
                Text(store.selectedCatalogueKind.title)
                    .font(.catalogueLargeTitle)
                    .foregroundStyle(Theme.primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.horizontal, 18)
                    .padding(.top, 24)
                    .padding(.bottom, 12)

                Group {
                    if store.animals.isEmpty && !store.isLoading {
                        EmptyCatalogueView(catalogueKind: store.selectedCatalogueKind)
                    } else {
                        CatalogueGridView(
                            animals: store.animals,
                            catalogueKind: store.selectedCatalogueKind,
                            onDelete: { store.send(.deleteAnimal($0.id)) }
                        )
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .background(Theme.background)
            .navigationTitle("")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .principal) {
                    catalogueMenu
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        addAnimalTapped()
                    } label: {
                        Label("Add \(store.selectedCatalogueKind.singularName)", systemImage: "camera.fill")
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
                AnimalDetailView(store: detailStore)
            }
        }
        .font(.catalogueBody)
        .task { await store.send(.task(selectedCatalogueKind)).finish() }
        .sheet(item: $store.scope(state: \.capture, action: \.capture)) { captureStore in
            CaptureView(store: captureStore)
        }
        .fullScreenCover(item: $store.scope(state: \.milestoneGallery, action: \.milestoneGallery)) { galleryStore in
            MilestoneGalleryView(store: galleryStore)
        }
        .sheet(
            item: Binding(
                get: { store.presentingMilestoneTeaser },
                set: { if $0 == nil { store.send(.milestoneTeaserDismissed) } }
            )
        ) { teaser in
            MilestoneTeaserView(
                catalogueKind: teaser.catalogueKind,
                milestone: teaser.milestone,
                photoFileNames: teaser.photoFileNames,
                onUnlock: { store.send(.milestoneTeaserUnlockTapped) },
                onDismiss: { store.send(.milestoneTeaserDismissed) }
            )
        }
        .sheet(isPresented: $showSettings) {
            SettingsView(
                matchingThreshold: $matchingThreshold,
                showSightingLocation: $showSightingLocation,
                isPremium: store.isPremium,
                onUnlock: {
                    showSettings = false
                    store.send(.paywallPresentationChanged(true))
                },
                onRestore: { store.send(.restorePurchasesTapped) }
            )
        }
        .sheet(isPresented: $store.presentingPaywall.sending(\.paywallPresentationChanged)) {
            PaywallSheet(
                onEntitlementChanged: { store.send(.entitlementUpdated($0)) }
            )
        }
        .confirmationDialog("Add a \(store.selectedCatalogueKind.singularName)", isPresented: $showSourceDialog, titleVisibility: .visible) {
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
        .onChange(of: store.selectedCatalogueKind) { _, kind in
            selectedCatalogueKindRaw = kind.rawValue
        }
        #if os(iOS)
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker { data in
                store.send(.imageCaptured(data, matchThreshold: matchingThreshold))
            }
            .ignoresSafeArea()
        }
        #endif
        .tint(Theme.accent)
        .sensoryFeedback(.success, trigger: store.isPremium) { wasPremium, isPremium in
            isPremium && !wasPremium
        }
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
    private func addAnimalTapped() {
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
    @Binding var showSightingLocation: Bool
    let isPremium: Bool
    let onUnlock: () -> Void
    let onRestore: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if isPremium {
                        Label("Cat-A-Logue Plus unlocked", systemImage: "checkmark.seal.fill")
                            .foregroundStyle(.green)
                    } else {
                        Button {
                            onUnlock()
                        } label: {
                            Text("Unlock Cat-A-Logue Plus")
                                .font(.catalogueBody)
                        }
                        Button {
                            onRestore()
                        } label: {
                            Text("Restore Purchases")
                                .font(.catalogueBody)
                        }
                    }
                } header: {
                    Text("Cat-A-Logue Plus")
                } footer: {
                    Text("Add unlimited sightings across every catalogue with a one-time purchase.")
                }

                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Similarity threshold")
                            Spacer()
                            Text(matchingThreshold.formatted(.percent.precision(.fractionLength(0))))
                                .foregroundStyle(.secondary)
                        }
                        Slider(value: $matchingThreshold, in: 0.3...0.95, step: 0.05)
                    }
                } header: {
                    Text("Matching")
                        .font(.catalogueHeadline)
                }

                Section {
                    Toggle("Show sighting location", isOn: $showSightingLocation)
                } header: {
                    Text("Sightings")
                } footer: {
                    Text("Show or hide the location name on each sighting.")
                }
            }
            .navigationTitle("")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("Settings")
                        .font(.catalogueHeadline)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Text("Done")
                            .font(.catalogueHeadline)
                    }
                }
            }
        }
        .font(.catalogueBody)
    }
}

/// The paywall sheet. Uses RevenueCatUI's remotely-configured paywall when the SDK is linked;
/// otherwise shows a graceful placeholder so the app builds and the flow is testable.
private struct PaywallSheet: View {
    let onEntitlementChanged: (Bool) -> Void

    var body: some View {
        #if canImport(RevenueCatUI)
        PaywallView(displayCloseButton: true)
            .onPurchaseCompleted { info in
                let active = info.entitlements.active[Plus.entitlement] != nil
                assertEntitlementMatch(active, in: info)
                onEntitlementChanged(active)
            }
            .onRestoreCompleted { info in
                onEntitlementChanged(info.entitlements.active[Plus.entitlement] != nil)
            }
        #else
        PaywallPlaceholderView()
        #endif
    }

    #if canImport(RevenueCatUI)
    /// In DEBUG, a completed purchase that doesn't surface ``Plus/entitlement`` almost always means the
    /// identifier in ``Plus`` doesn't match the RevenueCat dashboard. Log the entitlements that *were*
    /// active so the mismatch is obvious, then trip an assertion to surface it in development.
    private func assertEntitlementMatch(_ active: Bool, in info: CustomerInfo) {
        #if DEBUG
        guard !active else { return }
        let found = info.entitlements.active.keys.sorted().joined(separator: ", ")
        assertionFailure(
            "Purchase completed but entitlement \"\(Plus.entitlement)\" is not active. "
            + "Active entitlements: [\(found.isEmpty ? "none" : found)]. "
            + "Check that Plus.entitlement matches the RevenueCat dashboard identifier exactly."
        )
        #endif
    }
    #endif
}

#if !canImport(RevenueCatUI)
/// Shown until the RevenueCat package is added. Explains what Plus offers.
private struct PaywallPlaceholderView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Image(systemName: "cat.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(.tint)
                Text("Cat-A-Logue Plus")
                    .font(.catalogueTitle)
                Text("Unlock unlimited sightings across every catalogue with a one-time purchase.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                Text("Add the RevenueCat package to enable purchasing.")
                    .font(.catalogueFootnote)
                    .foregroundStyle(.secondary)
            }
            .padding()
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Text("Close")
                            .font(.catalogueHeadline)
                    }
                }
            }
        }
    }
}
#endif

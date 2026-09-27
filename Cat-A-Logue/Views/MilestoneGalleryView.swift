import ComposableArchitecture
import SwiftUI

/// The milestone gallery ceremony: a brief celebratory intro, then an auto-advancing walk through
/// the catalogue's photos, alternating framed "paintings" and pedestal "statues" for rhythm. Drag
/// the wall to take over from the automatic walk at any point.
struct MilestoneGalleryView: View {
    @Bindable var store: StoreOf<MilestoneGalleryFeature>

    /// Mirrors `store.currentIndex` for `.scrollPosition(id:)`. Driving the scroll this way (an
    /// iOS 17+ API, well within this app's iOS 26 floor) lets the same binding both auto-advance
    /// programmatically and report back when a visitor drags the wall themselves — see the two
    /// `onChange` handlers below.
    @State private var scrollPositionID: Int?

    private var milestoneTitle: String {
        "\(store.milestone) \(store.catalogueKind.pluralName) framed!"
    }

    var body: some View {
        ZStack {
            hallBackdrop

            if store.phase == .walking {
                walkingContent
                    .transition(.opacity)
            }

            if store.phase == .intro {
                introContent
                    .transition(.opacity)
            }

            closeButton
        }
        .animation(.easeInOut(duration: 0.5), value: store.phase)
        .statusBarHidden()
        .task { await store.send(.task).finish() }
        .sensoryFeedback(.success, trigger: store.phase) { old, new in
            old == .intro && new == .walking
        }
        .onChange(of: store.currentIndex) { _, newIndex in
            withAnimation(.easeInOut(duration: 1.1)) {
                scrollPositionID = newIndex
            }
        }
        .onChange(of: scrollPositionID) { _, newValue in
            // Only a visitor-driven drag lands here: a programmatic advance (above) sets
            // `scrollPositionID` to a value that already equals `store.currentIndex`.
            guard let newValue, newValue != store.currentIndex else { return }
            store.send(.userInteracted(currentIndex: newValue))
        }
    }

    private var hallBackdrop: some View {
        LinearGradient(
            colors: [Theme.secondaryBackground, Theme.background],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
    }

    private var introContent: some View {
        VStack(spacing: 18) {
            Image(systemName: "trophy.fill")
                .font(.system(size: 64))
                .foregroundStyle(Theme.accent)
                .symbolEffect(.bounce, value: store.phase)

            Text(milestoneTitle)
                .font(.catalogueTitle)
                .foregroundStyle(Theme.primaryText)
                .multilineTextAlignment(.center)

            Text("Step into your gallery.")
                .font(.catalogueBody)
                .foregroundStyle(Theme.secondaryText)
        }
        .padding(32)
    }

    private var walkingContent: some View {
        VStack(spacing: 0) {
            Text(milestoneTitle)
                .font(.catalogueHeadline)
                .foregroundStyle(Theme.primaryText)
                .padding(.top, 24)

            Spacer()

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .bottom, spacing: 36) {
                    ForEach(Array(store.photoFileNames.enumerated()), id: \.offset) { index, fileName in
                        GalleryFrame(index: index, fileName: fileName)
                            .id(index)
                    }
                }
                .padding(.horizontal, 60)
                .padding(.bottom, 24)
                .scrollTargetLayout()
            }
            .scrollPosition(id: $scrollPositionID)

            Spacer()

            if !store.photoFileNames.isEmpty {
                Text("\(min(store.currentIndex + 1, store.photoFileNames.count)) of \(store.photoFileNames.count)")
                    .font(.catalogueCaption)
                    .foregroundStyle(Theme.secondaryText)
                    .padding(.bottom, 20)
            }
        }
    }

    private var closeButton: some View {
        VStack {
            HStack {
                Spacer()
                Button {
                    store.send(.closeButtonTapped)
                } label: {
                    Image(systemName: "xmark")
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(Theme.primaryText)
                        .frame(width: 44, height: 44)
                        .background(.regularMaterial, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close gallery")
                .padding()
            }
            Spacer()
        }
    }
}

/// One wall item: a framed painting most of the time, a pedestal statue every fourth item for
/// visual rhythm.
private struct GalleryFrame: View {
    let index: Int
    let fileName: String

    var body: some View {
        Group {
            if index % 4 == 3 {
                StatuePlinthView(fileName: fileName)
            } else {
                FramedPaintingView(fileName: fileName)
            }
        }
        .frame(height: 320, alignment: .bottom)
    }
}

/// A photo hung in an ornate gold-leaf frame with a mat border.
private struct FramedPaintingView: View {
    let fileName: String

    var body: some View {
        SightingImage(fileName: fileName)
            .frame(width: 190, height: 230)
            .clipped()
            .padding(14)
            .background(Theme.surface)
            .overlay {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [Theme.accent, Theme.accent.opacity(0.55), Theme.accent],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 10
                    )
            }
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            .shadow(color: .black.opacity(0.35), radius: 14, y: 10)
    }
}

/// A photo masked into an arched silhouette, spotlit, atop a plinth — the "statue" variant.
private struct StatuePlinthView: View {
    let fileName: String

    var body: some View {
        VStack(spacing: 0) {
            SightingImage(fileName: fileName)
                .frame(width: 150, height: 190)
                .clipShape(ArchShape())
                .overlay { ArchShape().stroke(Theme.accent, lineWidth: 3) }
                .background {
                    RadialGradient(
                        colors: [.white.opacity(0.35), .clear],
                        center: .top,
                        startRadius: 4,
                        endRadius: 150
                    )
                }
                .shadow(color: .black.opacity(0.3), radius: 12, y: 8)

            TrapezoidShape()
                .fill(Theme.secondaryBackground)
                .frame(width: 120, height: 36)
                .overlay { TrapezoidShape().stroke(Theme.separator, lineWidth: 1) }
        }
    }
}

/// A rounded arch — flat sides, semicircular top — used to mask a "statue" photo.
private struct ArchShape: Shape {
    func path(in rect: CGRect) -> Path {
        let radius = rect.width / 2
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + radius))
        path.addArc(
            center: CGPoint(x: rect.midX, y: rect.minY + radius),
            radius: radius,
            startAngle: .degrees(180),
            endAngle: .degrees(0),
            clockwise: false
        )
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

/// A narrower-at-top trapezoid — a simple plinth silhouette.
private struct TrapezoidShape: Shape {
    func path(in rect: CGRect) -> Path {
        let inset = rect.width * 0.15
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + inset, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - inset, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

#if DEBUG
#Preview("Milestone Gallery") {
    prepareDependencies { $0.animalStore.loadImage = { name in Animal.previewPhotos[name] ?? Data() } }
    return MilestoneGalleryView(
        store: Store(
            initialState: MilestoneGalleryFeature.State(
                catalogueKind: .cats,
                milestone: 10,
                photoFileNames: Array(Animal.previewPhotos.keys).sorted()
            )
        ) {
            MilestoneGalleryFeature()
        }
    )
}
#endif

import ComposableArchitecture
import SwiftUI

/// The milestone gallery ceremony: a brief celebratory intro, then an auto-advancing walk through
/// the catalogue's photos. The wall is grouped into one "exhibit" per animal — a museum placard in
/// swirly script, naming where it's been spotted, followed by its photos (framed paintings, with
/// its most recent sighting presented as a statue) — and stays vertically centred on screen
/// regardless of device size. Drag the wall to take over from the automatic walk at any point.
struct MilestoneGalleryView: View {
    @Bindable var store: StoreOf<MilestoneGalleryFeature>

    /// Mirrors `store.currentIndex` for `.scrollPosition(id:)`. Driving the scroll this way (an
    /// iOS 17+ API, well within this app's iOS 26 floor) lets the same binding both auto-advance
    /// programmatically and report back when a visitor drags the wall themselves — see the two
    /// `onChange` handlers below.
    @State private var scrollPositionID: Int?

    /// Uses the catalogue's true live count, not the (possibly lower) threshold that triggered
    /// this ceremony — a catalogue that already held more sightings than the next threshold
    /// before this capture would otherwise show a number the visitor doesn't recognize.
    private var milestoneTitle: String {
        "\(store.count) \(store.catalogueKind.pluralName) framed!"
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
        VStack(spacing: 14) {
            Image(systemName: "trophy.fill")
                .font(.system(size: 64))
                .foregroundStyle(Theme.accent)
                .symbolEffect(.bounce, value: store.phase)

            Text("Congratulations")
                .font(.swirly(size: 42))
                .foregroundStyle(Theme.accent)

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
        ZStack {
            // Centred independently of the title/progress overlay's heights, so the wall itself
            // always sits dead-centre vertically rather than merely occupying leftover space.
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .bottom, spacing: 36) {
                    ForEach(Array(wallItems.enumerated()), id: \.offset) { index, item in
                        wallItemView(item)
                            .id(index)
                    }
                }
                .padding(.horizontal, 60)
                .scrollTargetLayout()
            }
            .scrollPosition(id: $scrollPositionID)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)

            VStack {
                Text(milestoneTitle)
                    .font(.catalogueHeadline)
                    .foregroundStyle(Theme.primaryText)
                    .padding(.top, 24)

                Spacer()

                if !wallItems.isEmpty {
                    Text("\(min(store.currentIndex + 1, wallItems.count)) of \(wallItems.count)")
                        .font(.catalogueCaption)
                        .foregroundStyle(Theme.secondaryText)
                        .padding(.bottom, 20)
                }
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

    /// One item per animal's placard, followed by its photos — flattened into a single sequence
    /// so the reducer's linear `currentIndex`/auto-advance still works unchanged.
    private var wallItems: [WallItem] {
        store.exhibits.flatMap { exhibit -> [WallItem] in
            let lastIndex = exhibit.photoFileNames.count - 1
            let photos = exhibit.photoFileNames.enumerated().map { index, fileName in
                // The final, most recent photo of each exhibit is presented as a statue — a
                // little "grand finale" beat as the walk leaves each animal's cluster.
                WallItem.photo(fileName: fileName, isStatue: index == lastIndex)
            }
            return [.placard(exhibit)] + photos
        }
    }

    @ViewBuilder
    private func wallItemView(_ item: WallItem) -> some View {
        switch item {
        case let .placard(exhibit):
            PlacardView(exhibit: exhibit)
        case let .photo(fileName, isStatue):
            if isStatue {
                StatuePlinthView(fileName: fileName)
            } else {
                FramedPaintingView(fileName: fileName)
            }
        }
    }
}

/// One frame on the wall: either an animal's museum placard, or one of its photos.
private enum WallItem: Identifiable {
    case placard(MilestoneGalleryFeature.State.Exhibit)
    case photo(fileName: String, isStatue: Bool)

    var id: String {
        switch self {
        case let .placard(exhibit):
            return "placard-\(exhibit.id)"
        case let .photo(fileName, _):
            return "photo-\(fileName)"
        }
    }
}

/// A museum placard introducing one animal's exhibit: its name in swirly script, a flourish
/// reflecting back on where it's been sighted, and a sighting count.
private struct PlacardView: View {
    let exhibit: MilestoneGalleryFeature.State.Exhibit

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "scribble.variable")
                .font(.title3)
                .foregroundStyle(Theme.accent)

            Text(exhibit.name)
                .font(.swirly(size: 46))
                .foregroundStyle(Theme.primaryText)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.6)

            if let subtitle = exhibit.subtitle {
                Text(subtitle)
                    .font(.system(.footnote, design: .serif).italic())
                    .foregroundStyle(Theme.secondaryText)
                    .multilineTextAlignment(.center)
            }

            Text("\(exhibit.photoFileNames.count) sighting\(exhibit.photoFileNames.count == 1 ? "" : "s")")
                .font(.catalogueCaption2)
                .foregroundStyle(Theme.secondaryText)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Theme.surface, in: Capsule())
        }
        .padding(20)
        .frame(width: 220, height: 320)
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

private extension Font {
    /// A decorative script face for the gallery's museum placards. "Snell Roundhand" ships as a
    /// standard system font on Apple platforms; if it's ever unavailable on some platform, SwiftUI
    /// falls back to the system font rather than failing to render.
    static func swirly(size: CGFloat) -> Font {
        .custom("SnellRoundhand-Bold", size: size)
    }
}

#if DEBUG
#Preview("Milestone Gallery") {
    prepareDependencies { $0.animalStore.loadImage = { name in Animal.previewPhotos[name] ?? Data() } }
    let photoNames = Array(Animal.previewPhotos.keys).sorted()
    let exhibits = [
        MilestoneGalleryFeature.State.Exhibit(
            id: UUID(),
            name: "Whiskers",
            photoFileNames: Array(photoNames.prefix(3)),
            placeNames: ["Regent's Park", "Camden Lock"]
        ),
        MilestoneGalleryFeature.State.Exhibit(
            id: UUID(),
            name: "Cleo",
            photoFileNames: Array(photoNames.suffix(2)),
            placeNames: []
        ),
    ]
    return MilestoneGalleryView(
        store: Store(
            initialState: MilestoneGalleryFeature.State(
                catalogueKind: .cats,
                milestone: 10,
                exhibits: exhibits
            )
        ) {
            MilestoneGalleryFeature()
        }
    )
}
#endif

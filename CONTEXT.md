# Cat-A-Logue

An app for cataloguing sighted neighbourhood animals — photographing them, matching new sightings to existing catalogue entries, and tracking stats per entry. Originally cat-only; now supports birds and dogs too via `CatalogueKind`.

## Language

**Cat**:
The type name for a catalogued entry of *any* species (`Cat`, `CatMatcher`, `CatStoreClient`, `CatCardView`, etc. all apply equally to birds and dogs when `catalogueKind` is `.birds`/`.dogs`). This is legacy naming from before multi-species support was added, not a deliberate generic term — it hasn't been reconciled with `CatalogueKind` yet. Don't assume "Cat"-prefixed types are cat-specific; check `catalogueKind` when species matters.
_Avoid_: assuming Cat-prefixed types are species-specific.

**CatalogueKind**:
Which species a catalogue entry belongs to (`.cats`, `.birds`, `.dogs`). Determines display copy (title, singular/plural names) but does not yet affect the underlying `Cat`-typed model or matching logic.

**Sighting**:
A single photographed encounter with a catalogued entry, with its own date, coordinate, place name, notes, and Vision feature prints. A `Cat` accumulates many sightings over time.

**Cover photo**:
`Cat.coverPhotoFileName` — the photo from the *most recent* sighting, used for "last seen" and as a fallback cover image. Distinct from the card view's own randomized featured-photo choice, which is a display-only detail and not part of this glossary.

**Milestone**:
A sighting-count threshold (10, then every 25 — 10, 25, 50, 75, …) tracked separately per `CatalogueKind` (`Milestone.highestCrossed`). A premium user crossing one gets the milestone gallery ceremony — a one-time, non-revisitable celebration that walks through that catalogue's photos as framed paintings and plinth statues. A free user can only ever reach the first threshold (the free entry limit is below the second), and sees a locked teaser leading to the paywall instead; if they unlock Plus afterward, the held celebration (`AppFeature.State.pendingMilestoneCelebration`) replays in full.

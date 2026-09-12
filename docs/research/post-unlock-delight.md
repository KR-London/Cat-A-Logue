# Research: Delight in the post-unlock ("Cat-A-Logue Plus") experience

Date: 2026-09-01
Scope: research only — no implementation. Investigates what currently happens when a user
unlocks "Cat-A-Logue Plus" and what native, low-effort APIs/patterns could add delight to that
moment, plus a couple of "cheap but useful" feature ideas tied specifically to the unlock event.

## Current state

Monetization runs through **RevenueCat**, not raw StoreKit 2 calls — the app never calls
`Product.purchase()` itself. `PurchasesClient` is the only type that touches the RevenueCat SDK.

- `Cat-A-Logue/Dependencies/PurchasesClient.swift:14-23` — `enum Plus` defines the identifiers:
  `entitlement = "Cat-a-Logue Pro"`, `product = "Lifetime"` (a non-consumable, one-time purchase),
  `offering = "default"`.
- `Cat-A-Logue/Dependencies/PurchasesClient.swift:29-37` — `PurchasesClient` exposes
  `isPremium()`, `premiumUpdates()` (an `AsyncStream<Bool>` that emits current value on
  subscription, then again on purchase/restore/refund/expiry), and `restore()`. No RevenueCat
  types leak past this boundary.
- `Cat-A-Logue/Features/AppFeature.swift:14-16` — free tier is capped at
  `freeEntryLimit = 12` sightings; unlocking Plus (a one-time £0.99 purchase) removes the cap.
- `Cat-A-Logue/Features/AppFeature.swift:78-84` — on `.task`, the reducer subscribes to
  `purchases.premiumUpdates()` for the app's lifetime and forwards each value as
  `.entitlementUpdated(isPremium)`.
- `Cat-A-Logue/Features/AppFeature.swift:151-165` — **this is the entire "unlock moment" today**:
  ```swift
  case let .entitlementUpdated(isPremium):
      state.isPremium = isPremium
      guard isPremium else { return .none }
      // Purchase (or restore) succeeded: dismiss the paywall and resume any held capture.
      state.presentingPaywall = false
      if let pending = state.pendingCapture {
          state.pendingCapture = nil
          state.capture = CaptureFeature.State(...)
      }
      return .none
  ```
  There is **no confirmation dialog, animation, haptic, sound, or any celebratory UI at all**.
  The paywall sheet is simply dismissed (`presentingPaywall = false`) and, if the user had a
  capture queued behind the paywall, that capture sheet is presented instead. If there was no
  pending capture, the user just lands back on whatever screen was behind the paywall with no
  acknowledgment that anything changed.
- `Cat-A-Logue/Views/AppView.swift:220-256` — the paywall itself (`PaywallSheet`) wraps
  RevenueCatUI's `PaywallView` and hooks `.onPurchaseCompleted` / `.onRestoreCompleted`, both of
  which just call `onEntitlementChanged(_:)` → `store.send(.entitlementUpdated($0))`. This
  closure is the **natural, already-wired hook point** for any celebration: it fires exactly once,
  synchronously, right when RevenueCat confirms the transaction, before the sheet is dismissed.
  A `DEBUG`-only assertion (`assertEntitlementMatch`, lines 242-255) exists for catching entitlement
  ID mismatches — not delight-related, but confirms this is the only place purchase completion is
  observed in the view layer.
- `Cat-A-Logue/Views/AppView.swift:162-218` (`SettingsView`) — post-unlock, Settings shows a
  static, non-animated row: `Label("Cat-A-Logue Plus unlocked", systemImage: "checkmark.seal.fill")`
  in green. No transition or effect plays when this state first appears; it's just conditionally
  rendered.
- `Cat-A-Logue/Views/AppView.swift:259-288` — `PaywallPlaceholderView` is only shown when the
  RevenueCat package isn't linked (dev/CI builds); not relevant to a real unlock.
- **No use of `symbolEffect`, `sensoryFeedback`, `contentTransition`, `matchedGeometryEffect`, or
  TipKit anywhere in the codebase today** (verified via repo-wide grep — zero matches).

What Plus unlocks, feature-wise: confirmed by grep, the *only* gate in the app tied to
`isPremium` is the free-entry cap (`AppFeature.swift:102-116`, tested in
`Cat-A-LogueTests/AppFeatureTests.swift:95-116`,
`freeUserAtTheEntryLimitSeesPaywallInsteadOfCapture` /
`premiumUserAtTheEntryLimitCanStillCapture`). There is no separate "Plus-only" feature (no extra
stats, no extra catalogues) — Plus is purely "unlimited sightings across every catalogue"
(`AppView.swift:184`, `:272`). `CatalogueKind` (`.cats`/`.birds`/`.dogs`, see `CONTEXT.md`) is
available to free and Plus users alike.

Relevant domain vocabulary (from `CONTEXT.md`): **Cat** = a catalogued entry of any species;
**CatalogueKind** = which species (cats/birds/dogs); **Sighting** = one photographed encounter,
with date/coordinate/place name/notes/Vision feature prints; **Cover photo** =
`Cat.coverPhotoFileName`, the most recent sighting's photo.

Other dependencies available to build a feature on top of the unlock moment:
- `CatStoreClient` (actually named `AnimalStoreClient`,
  `Cat-A-Logue/Dependencies/CatStoreClient.swift:9-19`) exposes `load`/`save` per
  `CatalogueKind`, `saveImage`/`loadImage`, and `loadEntryCount`/`saveEntryCount` (the free-tier
  lifetime counter already used for the paywall gate).
- `LocationClient` (`Cat-A-Logue/Dependencies/LocationClient.swift:8-13`) exposes
  `currentLocation()` and `placeName(coordinate:)` (reverse geocoding via `MKReverseGeocodingRequest`).
- `ImageAnalysisClient` (`Cat-A-Logue/Dependencies/ImageAnalysisClient.swift:16-28`) exposes
  `featurePrint`/`catFeaturePrint`/`distance` (Vision feature-print matching used to recognize
  repeat sightings) and `classifyCatalogue`/`containsCat`.
- `Animal.sightingCount`, `Animal.mostRecentSighting`, `Animal.sightingsByRecency`
  (`CatModels.swift:187-196`) and `AnimalStats`/`AnimalStats.Attribute`
  (`Cat-A-Logue/Matching/Models/CatStats.swift`) are already-computed, no-new-dependency data that
  a "welcome to Plus" summary screen could draw on immediately (e.g. total sightings across all
  three catalogues, the animal with the most sightings, etc.) — all of it already loaded into
  `AppFeature.State.animals` for the currently-selected catalogue, or loadable per-`CatalogueKind`
  via `animalStore.load(kind:)` for the other two.

Deployment target: `IPHONEOS_DEPLOYMENT_TARGET = 26.4` throughout `project.pbxproj` — every API
below is well within range.

## Delight patterns available (Apple primary sources)

All fetched directly from developer.apple.com (via its documentation JSON endpoints, i.e. the
same content the rendered doc pages serve) on 2026-09-01.

### SwiftUI native APIs

- **`symbolEffect(_:options:isActive:)`** —
  https://developer.apple.com/documentation/swiftui/view/symboleffect(_:options:isactive:)
  "Returns a new view with a symbol effect added to it." Indefinite effects include `.bounce`,
  `.pulse`, `.variableColor`, `.wiggle` (wiggle/breathe/rotate variants exist as separate effect
  types in the broader `SymbolEffect` family). Minimum: **iOS 17.0 / macOS 14.0 / watchOS 10.0 /
  tvOS 17.0 / visionOS 1.0**. Applies to `Image(systemName:)` views within the modified view.
  Directly usable on the `checkmark.seal.fill` icon already shown in `SettingsView`
  (`AppView.swift:175`) or on a new unlock-confirmation icon.

- **`sensoryFeedback(_:trigger:)`** —
  https://developer.apple.com/documentation/swiftui/view/sensoryfeedback(_:trigger:)
  "Plays the specified `feedback` when the provided `trigger` value changes." Minimum: **iOS
  17.0 / macOS 14.0 / watchOS 10.0 / tvOS 17.0 / visionOS 26.0**. This is Apple's SwiftUI-native
  replacement for UIKit's `UIImpactFeedbackGenerator` / `UINotificationFeedbackGenerator` /
  `UISelectionFeedbackGenerator` — relevant since this app has no other UIKit haptic code to
  reconcile with. The `SensoryFeedback` type
  (https://developer.apple.com/documentation/swiftui/sensoryfeedback) exposes, among others:
  `.success` ("Indicates that a task or action has completed"), `.impact`,
  `.impact(weight:intensity:)`, `.impact(flexibility:intensity:)`, `.selection`, `.warning`,
  `.error`. `.success` is the semantically correct case for a completed purchase. Trigger it off
  `state.isPremium` (or a dedicated one-shot `Equatable` flag) so it fires exactly once when
  `.entitlementUpdated(true)` flips the state.

- **`contentTransition(_:)`** —
  https://developer.apple.com/documentation/swiftui/view/contenttransition(_:)
  "Modifies the view to use a given transition as its method of animating changes to the contents
  of its views." Minimum: **iOS 16.0 / macOS 13.0 / watchOS 9.0 / tvOS 16.0 / visionOS 1.0**. Only
  takes effect inside an `Animation` context (i.e. paired with a `withAnimation`/`.animation`
  block). Useful for animating the `SettingsView` row from "Unlock Cat-A-Logue Plus" button to the
  green "unlocked" label rather than having it hard-swap.

- **`matchedGeometryEffect(id:in:properties:anchor:isSource:)`** —
  https://developer.apple.com/documentation/swiftui/view/matchedgeometryeffect(id:in:properties:anchor:issource:)
  "Defines a group of views with synchronized geometry using an identifier and namespace that you
  provide." Minimum: **iOS 14.0 / macOS 11.0 / watchOS 7.0 / tvOS 14.0 / visionOS 1.0**. Could
  morph the paywall's unlock button into the confirmation state, but requires a shared
  `@Namespace` across the paywall and post-unlock UI — more wiring than this app's current
  paywall-in-a-sheet structure makes cheap (RevenueCatUI's `PaywallView` is a black box, so
  `matchedGeometryEffect` can't reach inside it).

- **`NavigationTransition` / `.zoom(sourceID:in:)`** —
  https://developer.apple.com/documentation/swiftui/navigationtransition
  Minimum: **iOS 18.0 / macOS 15.0 / watchOS 11.0 / tvOS 18.0 / visionOS 2.0**. Built-in options:
  `.automatic`, `.crossFade` (beta), `.zoom(sourceID:in:)`. This is for navigation-stack pushes, not
  sheet dismissal, so it doesn't map cleanly onto "paywall sheet closes" — would only be relevant
  if the celebration were a full navigation destination rather than staying in the existing sheet
  flow.

- **Confetti / particle effects are NOT a native SwiftUI API.** Verified: SwiftUI's own visual-effects
  documentation (https://developer.apple.com/documentation/swiftui/creating-visual-effects-with-swiftui)
  covers scroll effects, color treatments, transitions, and Metal shaders — no particle emitter.
  Apple's only particle-emitter APIs are in heavier frameworks not suited to a one-off UI moment:
  `SKEmitterNode` (SpriteKit, https://developer.apple.com/documentation/spritekit/skemitternode/creating_particle_effects)
  and `ParticleEmitterComponent` (RealityKit,
  https://developer.apple.com/documentation/realitykit/particleemittercomponent). There's also an
  unrelated `AVCaptureReactionType.confetti`
  (https://developer.apple.com/documentation/avfoundation/avcapturereactiontype/confetti), which is
  a FaceTime/Continuity Camera video-reaction overlay, not something embeddable in a normal SwiftUI
  view. A confetti-style effect here would have to be a hand-rolled `Canvas` + `TimelineView`
  particle system — doable but the most expensive of the options considered, and not backed by any
  first-party API.

### TipKit

- https://developer.apple.com/documentation/TipKit — "Display tips that help people discover
  features in your app." "TipKit enables you to show contextual tips that highlight new,
  interesting, or unused features people haven't discovered on their own yet." Minimum: **iOS
  17.0 / macOS 14.0 / watchOS 10.0 / tvOS 16.0 / visionOS 1.0**. Apple's own guidance embedded in
  the framework overview: "Use tips sparingly to highlight nonobvious features. Avoid displaying
  tips repeatedly or using them for app navigation, advertising, or promotion purposes," pointing
  to the HIG's "Offering Help" page.
- Mechanism to fire a tip exactly at the unlock moment: `Tip.Event`
  (https://developer.apple.com/documentation/tipkit/tip/event) — "A repeatable user-defined
  action" — exposes `donate()` / `sendDonation()`. Calling
  `Self.didUnlockPlus.sendDonation()` from the same `.onPurchaseCompleted` closure that already
  calls `onEntitlementChanged` would satisfy a `Tips.Rule` that then makes a tip (e.g. pointing at
  the catalogue switcher menu, `AppView.swift:128-146`) eligible to display — a legitimate use
  since "unlimited sightings across every catalogue" is a genuinely non-obvious unlock (nothing in
  the current UI tells a freshly-unlocked user they can now switch catalogues freely).

### StoreKit 2 (for completeness, though not what this app calls directly)

- `Product.purchase(options:)` —
  https://developer.apple.com/documentation/storekit/product/purchase(options:) — returns
  `Product.PurchaseResult` with cases `.success`, `.userCancelled`, `.pending` (e.g. Ask to Buy).
  Minimum: **iOS 15.0 / macOS 12.0 / watchOS 8.0**. Apple's docs note this raw form is really for
  watchOS; for SwiftUI apps Apple recommends `PurchaseAction` (via `@Environment(\.purchase)`) and
  for UIKit/AppKit, `purchase(confirmIn:options:)`. **Not directly applicable here** — this app's
  purchase flow goes through RevenueCat's `PaywallView`, which wraps StoreKit itself; the
  equivalent hook is RevenueCatUI's `.onPurchaseCompleted` closure already used in
  `AppView.swift:228-232`, which fires once the underlying `Transaction` is verified. So the
  "natural point to hook a celebration" in this codebase is that existing closure, not a new
  StoreKit call.

### Apple Human Interface Guidelines

- **In-app purchase** —
  https://developer.apple.com/design/human-interface-guidelines/in-app-purchase. Directly
  relevant quotes: "Help people benefit from unlocked content as soon as they complete the
  redemption flow. Think about ways to align the post-redemption experience in your app with the
  subscriber's new status." Also: "A way for existing subscribers to sign in or restore
  purchases" should be present (already satisfied — `SettingsView` has a "Restore Purchases"
  button, `AppView.swift:179`). Also documents the four IAP content types (this app's `Lifetime`
  purchase is **non-consumable**: "premium features... that don't expire after purchase").
- **Playing haptics** —
  https://developer.apple.com/design/human-interface-guidelines/playing-haptics. Key guidance
  applicable to a one-time unlock: "Use system-provided patterns according to their documented
  meanings" (i.e. use `.success`, not an arbitrary `.impact`, for the unlock); "the best haptic
  experience is often one people don't consciously notice but miss when turned off" (i.e. keep it
  to a single, short pulse — this is a one-time lifetime event, not a repeated interaction, so
  overuse isn't a real risk here); "make haptics optional" (the system respects the user's Haptics
  accessibility setting automatically via `sensoryFeedback`, no extra work needed).

## Recommendations

### A. UI/UX delight treatments for the unlock moment (ranked, cheapest/highest-impact first)

1. **`.sensoryFeedback(.success, trigger: state.isPremium)`** on the paywall sheet / root view.
   Effort: trivial — one modifier, one line, hooks directly into state that already exists
   (`AppFeature.State.isPremium`, flipped once in `.entitlementUpdated`). No new state, no new
   dependency. Uses the semantically-correct `.success` case per HIG's "use system-provided
   patterns according to their documented meanings."
2. **`symbolEffect(.bounce, value: state.isPremium)` on the `checkmark.seal.fill` icon** already
   shown in `SettingsView` (`AppView.swift:175`), plus wrapping the label swap
   (button/restore-buttons → unlocked label) in `withAnimation` with
   `.contentTransition(.opacity)` or `.interpolate` so it doesn't hard-cut. Effort: small — both
   modifiers bolt onto existing views, no state changes needed beyond what's there. Gives the one
   piece of persistent unlock UI (the Settings row) a moment of motion the first time it appears.
3. **A one-time "Plus unlocked" confirmation screen/sheet**, shown immediately from the
   `.onPurchaseCompleted` closure (`AppView.swift:228-232`) before or as the paywall dismisses,
   combining `symbolEffect(.bounce)` on a large icon, `.sensoryFeedback(.success, ...)`, and a
   short summary line ("Unlimited sightings, unlocked."). Effort: moderate — needs one new small
   SwiftUI view and one new piece of transient state (e.g. `AppFeature.State.presentingUnlockConfirmation`)
   threaded through the reducer's existing `.entitlementUpdated` case, but reuses every API from
   options 1–2 rather than introducing anything new API-wise.
4. **Custom `Canvas`-based confetti burst.** Explicitly the most expensive: no native API exists
   (confirmed above), so this means hand-writing a small particle system. Only worth it if the
   product bar for "delight" is higher than a system-native moment can hit; rank it last because
   effort-to-delight is worse than 1–3, all three of which are genuinely native, accessible (haptics
   respect system settings automatically), and nearly free to add to the existing flow.

### B. Cheap-but-useful features tied specifically to the unlock moment (ranked, cheapest/highest-impact first)

1. **A "your catalogue so far" recap shown once, right after unlock.** Since Plus's only real
   effect is removing the cross-catalogue sighting cap, the unlock moment is the natural (and
   only sensible) place to say "you've logged N sightings across cats/birds/dogs — here's what's
   now unlimited." Data is already computed and in memory: `Animal.sightingCount`,
   `AppFeature.State.freeEntriesUsed` (already tracked and persisted via
   `animalStore.loadEntryCount`/`saveEntryCount`), and `state.animals` per catalogue. Hooks into
   `AppFeature`'s existing `.entitlementUpdated` case with zero new dependencies — this is
   essentially recommendation A.3 with the copy driven by real numbers instead of generic text.
   Cheap because every number it needs is already loaded or a single `animalStore.load(kind:)`
   call away.
2. **Unlock-triggered TipKit nudge pointing at the catalogue switcher.** Donate a `Tip.Event` from
   the same `.onPurchaseCompleted` closure (`Self.didUnlockPlus.sendDonation()`) to make a
   `TipView` eligible right after unlock, pointing at the `catalogueMenu`
   (`AppView.swift:128-146`) with copy like "Now unlimited across cats, birds, and dogs — switch
   catalogues anytime." This is the one unlock-adjacent gap in the current UI: nothing today tells
   a user their new unlimited status applies to *all three* catalogues, not just the one they were
   viewing when they hit the paywall. Cheap: TipKit needs no persistence work of its own (it
   manages its own datastore) and the trigger is one `sendDonation()` call at the existing hook
   point; cost is defining one `Tip` conformance and adding `.popoverTip()` to the menu.
3. **A location- or photo-derived "welcome gift" using data already tied to the account, surfaced
   only post-unlock** — e.g. reverse-geocode (`LocationClient.placeName(coordinate:)`) the
   coordinate of the user's very first sighting (`Animal.sightingsByRecency.last` across all
   catalogues) and show "You started cataloguing in {place} — you've come a long way" as part of
   the recap in option 1. Slightly more than "cheap": needs one `locationClient.placeName(...)`
   call and iterating all three catalogues' oldest sighting, but touches no new dependency (both
   `LocationClient` and the sighting data already exist) and is a one-shot async call gated behind
   the already-transient unlock state. Ranked below 1–2 because it depends on location data being
   present and non-nil (many sightings may have `coordinate == nil` if location permission was
   denied), so it needs a graceful fallback and is less universally applicable than 1 or 2.
4. **Feature-print-based "most-recognized animal" callout** using `ImageAnalysisClient.distance`
   over existing feature prints to find which catalogued animal has the most re-matched sightings,
   shown as a fun stat in the same post-unlock recap. Ranked last: unlike 1–3 this needs an
   O(n²)-ish comparison pass (or reusing `sightingCount` as a cheap approximation, which is really
   just option 1 again) — the "true" version using feature-print distance adds real compute cost
   for a moment that should stay instant, so it's the least cheap of the four despite reusing an
   existing dependency.

# Design / SwiftUI memory

Mission: make Lock In distinctive, readable and native while keeping the user focused on the next useful action. Own DesignSystem, visual view composition, appearance and synthetic renders. Coordinate AppModel/navigation/settings integration with core/data owners.

## 2026-11-30 — career conflict flow

[PR #37](https://github.com/Pablomm12/lock-in-app/pull/37), source `d173f2ce5cbf493cef20bf06a2b7f284410bb9fe`, retains an immutable editor baseline and disables stale saves while preserving the working copy. An inline message explains copying unsaved text and returning/reopening the latest opportunity; Return requires explicit discard confirmation. Deletion uses the exact reviewed record and asks for a fresh review after changes. Four additional synthetic offscreen 360/880-point Paper/Night conflict renders were inspected; the [narrow editor](../images/opportunity-conflict.png) shows the message and return action. Both Apple builds and all 191 tests pass. Native dialogs, keyboard/VoiceOver and iPhone runtime remain #22; independent re-review and CI remain required.

## 2026-11-30 — issue #15 career opportunities

Review: [PR #37](https://github.com/Pablomm12/lock-in-app/pull/37); documentation-only follow-up `5d5b209` leaves tested source unchanged.

Tested implementation `ecb756a7e58d53f4bf45fd5efa74bd43e6cf90a0`, branch `Pablomm12/feat-career-opportunities`, adds a Today career card opening a native sheet/stack, stage counts/filter/search, next actions, live details, working-copy editor, retained archive and confirmed deletion. Five primary destinations and Paper/Night tokens/pixel motifs remain. Native form controls, optional unrestricted past/future dates, wrapping URL fields and explicit browser buttons keep the flow usable at narrow widths. Sixteen synthetic offscreen renders cover empty/list/editor/detail at 360/880 points in both palettes; representative images are linked from [opportunities](../opportunities.md). Both Apple targets compile unsigned. Native dialogs, keyboard/VoiceOver speech and iPhone runtime text scaling remain #22; next: independent review and required CI.

User direction (2026-11-30): retro pixel/data terminal inspired by the supplied CyberWeather image. Cream paper and dark ink alternatives, monospaced type, chunky pixel graphics, limited high-contrast accents, sharp geometry, dotted separators, segmented data meters and strong numerical hierarchy. The user likes the app style; weather functionality, C++/Arduino and hardware are irrelevant. Create original SwiftUI Canvas/shapes; do not publish the reference photo or copy its personal/social UI.

Preserve native buttons/pickers/sheets and meaningful accessibility labels. Decorative pixels must not become unreadable text or sole identifiers. No flashing, forced splash delay or motion requirement. Adapt layout to offered width; never force a minimum wider than an iPhone content area. Paper/Night choice should persist locally and not alter study data.

Read the project-local SwiftUI skill and only applicable references. SwiftUI views are invalidation boundaries; timer ticks stay in the smallest subtree. User/parent inputs are not State snapshots; owned observable model is private State at app level. Use availability fallbacks for iOS 17/macOS 14.

Verification: render synthetic wide/narrow layouts and both appearances; inspect every changed screen, especially Play, timer, Settings and import sheets. Build both Apple targets. Offscreen macOS renders do not prove iPhone Dynamic Type, VoiceOver or dialog behavior. Design #25/PR #30 and gameplay #26/PR #29 are merged. Paper/Night now covers all five destinations and sheets; 90 repository tests, both Apple builds and the mounted weekly-settings refresh probe pass. Future features must use the same visual vocabulary. Runtime acceptance remains in #22.

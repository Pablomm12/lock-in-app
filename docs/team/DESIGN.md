# Design / SwiftUI memory

Mission: make Lock In distinctive, readable and native while keeping the user focused on the next useful action. Own DesignSystem, visual view composition, appearance and synthetic renders. Coordinate AppModel/navigation/settings integration with core/data owners.

User direction (2026-11-30): retro pixel/data terminal inspired by the supplied CyberWeather image. Cream paper and dark ink alternatives, monospaced type, chunky pixel graphics, limited high-contrast accents, sharp geometry, dotted separators, segmented data meters and strong numerical hierarchy. The user likes the app style; weather functionality, C++/Arduino and hardware are irrelevant. Create original SwiftUI Canvas/shapes; do not publish the reference photo or copy its personal/social UI.

Preserve native buttons/pickers/sheets and meaningful accessibility labels. Decorative pixels must not become unreadable text or sole identifiers. No flashing, forced splash delay or motion requirement. Adapt layout to offered width; never force a minimum wider than an iPhone content area. Paper/Night choice should persist locally and not alter study data.

Read the project-local SwiftUI skill and only applicable references. SwiftUI views are invalidation boundaries; timer ticks stay in the smallest subtree. User/parent inputs are not State snapshots; owned observable model is private State at app level. Use availability fallbacks for iOS 17/macOS 14.

Verification: render synthetic wide/narrow layouts and both appearances; inspect every changed screen, especially Play, timer, Settings and import sheets. Build both Apple targets. Offscreen macOS renders do not prove iPhone Dynamic Type, VoiceOver or dialog behavior. Design #25/PR #30 and gameplay #26/PR #29 are merged. Paper/Night now covers all five destinations and sheets; 90 repository tests, both Apple builds and the mounted weekly-settings refresh probe pass. Future features must use the same visual vocabulary. Runtime acceptance remains in #22.

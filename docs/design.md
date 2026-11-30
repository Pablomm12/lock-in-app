# Pixel terminal visual system

Lock In presents study tasks as a compact personal terminal: monospaced hierarchy, sharp panels, dotted rules, original pixel graphics and segmented readouts. The visual language supports a sustainable practice. Task names, controls and status remain ordinary readable text.

## Appearance

Settings → Your display offers **Paper** and **Night**, with Paper as the initial choice. `AppAppearance` stores only the local display preference through `@AppStorage("lockin.appearance")`. It does not change the progress JSON schema, study history, imports or exports. Both the main shell and sheets apply the preference, including native controls.

| Token | Paper | Night |
| --- | --- | --- |
| Background | `#EDE7D5` | `#101211` |
| Panel | `#F6F0DF` | `#171A18` |
| Raised control | `#E3DCC8` | `#252A26` |
| Primary text | `#292D25` | `#F1EEDC` |
| Accent | `#394A30` | `#D2E5A0` |
| Secondary text | `#62644F` | `#A6AD9E` |
| Rule / border | `#A39F88` | `#586052` |

Track colors have separate Paper/Night values. Names, symbols and numeric task counts accompany color. Native buttons, pickers, segmented controls, text editors, forms, tabs and split navigation retain keyboard and accessibility behavior. Native form and control geometry can retain system rounding.

## Shared components

- `Surface`: a square panel with a one-point border and 20-point content inset.
- `PageHeading`, `Eyebrow`, `TerminalSectionHeader`: semantic monospaced text hierarchy with wrapping section metadata.
- `PixelGlyph`: original 15 × 15 sprout, focus, flag and check motifs drawn in Canvas, snapped to the local display scale. These are decorative and hidden from accessibility.
- `DottedRule`: a static Canvas separator.
- `SegmentedMeter`: a bounded read-only display. Its containing view supplies the exact value and accessibility description; the cells are hidden from accessibility.
- `TrackBadge`, `MetricTile`, `PrimaryButtonStyle`, `QuietButtonStyle`: shared tokens and action emphasis.
- `AdaptiveColumns` and `EvenGrid`: layout from the offered width, retaining sibling identity. Plan filters wrap into a grid so every track stays reachable without horizontal scrolling.

Today uses actual selected-week task counts and current calendar-week study minutes. The focus display uses the existing deadline-based timer and its smallest `TimelineView` subtree; its pixels do not animate. Progress keeps the native Charts data and accessible labels, with square bars and dotted grid lines. Settings, manual logs and the import editor share the appearance. There is no boot delay, flashing, scanline effect or required motion.

The next Play destination can reuse these components without adding a second theme system. Navigation still derives its labels and order from `AppPage.allCases`; adding a destination requires the model case and one destination switch entry. Gameplay state and allowance controls are a separate feature.

## Validation — 2026-11-30

- `swift test`: all 70 existing tests pass (48 core, 22 app lifecycle/recovery). No domain or persistence behavior changed.
- `scripts/build-apple.sh all`: unsigned macOS and generic iOS Simulator builds pass with Xcode 27.2, Swift 6, macOS 14 / iOS 17 deployment targets.
- A synthetic `NSHostingView` harness renders 24 original app screenshots in ignored `artifacts/terminal-offscreen/`, covering both palettes: Today, Plan, Progress and Settings at 1080 and 350 points; Today with the accessibility size category at 350 points; a 1240-point Mac shell; a 540-point study form; and a 650-point import editor. The import harness only widens a private view's access level in a temporary source copy, leaving app source unchanged.
- A separate live hosting probe changes the same `AppStorage` preference Paper → Night → Paper and verifies changed background pixels and a reloaded defaults value. It uses an isolated synthetic defaults suite.
- Screenshots contain only the synthetic starter plan and synthetic logs. The supplied visual reference and personal data are not included in the repository or artifacts.

Offscreen Mac rendering establishes palette resolution, wrapping and hierarchy. It does not establish live keyboard traversal, VoiceOver output, native file dialog behavior, or iPhone text scaling. Local iOS runtime validation remains blocked by the host's CoreSimulator mismatch (installed 1174.9.2; Xcode requires 1174.21.0); generic iOS compilation succeeds. Physical-device and oldest-supported-OS acceptance remain pending. Independent review is required before merge.

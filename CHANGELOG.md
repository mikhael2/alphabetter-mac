# Changelog

## [1.3.3] — 2026-12-21 "Launch at Login Fix"

### Bug Fixes

- **Launch at Login Reliability & Feedback** — Replaced the `.onChange`-based toggle with a direct `Binding` backed by `SMAppService.mainApp.status` so failed registrations no longer trigger an extra `unregister()` loop.
- **System Settings & Error Handling** — Added inline status feedback for `.requiresApproval` and registration errors with a button to open **System Settings → Login Items**, and automatically resyncs state when the app becomes active.

## [1.3.2] — 2026-12-19 "Guided Permission Setup"

### New Features

- **Floating Permission Walkthrough** — Replaced the modal permission alert with a floating bubble that centers on launch, docks beside **System Settings**, and walks you through each step with visual previews (including `<`/`>` manual fallback and click-any-IPA-symbol recall if dismissed).
- **Multi-OS Permission Flows** — Tailored guidance for macOS 27.3+ (**System & App Protection Override** + **Input Monitoring** with **Quit & Reopen** hint), macOS 27.0–27.2 (**Device Control and Data Access** + **Input Monitoring**), and macOS 14.6–26.x (**Accessibility** + **Input Monitoring**).
- **Setup Complete Card** — Displays a one-time `"You're all set!"` bubble (persisted across **Quit & Reopen**) with quick shortcut reminders (`Right ⌥ + Letter` and `Right ⌥ + Space`).

### Improvements

- **Documentation & Screenshots** — Updated [README](README.md) for the floating setup guide, fixed install step numbering, restored the macOS 27.3 warning sheet image, and renamed screenshots semantically.
- **Internal Cleanup** — Renamed `showAccessibilityAlertIfNeeded` / `hasShownAccessibilityAlert` to `showPermissionGuideIfNeeded` / `hasShownPermissionGuide`.

## [1.3.1] — 2026-12-09 "macOS 27.3 Compatibility Fix"

### Bug Fixes

- **Fixed Launch Crash on macOS 27.3** — Removed the unused `Sparkle.framework` dependency and switched release builds to ad-hoc signing so Hardened Runtime Library Validation no longer aborts the app on launch (`Team ID` mismatch) and builds never rely on expiring personal certificates.
- **macOS 27.3 Permissions Guidance** — Updated the in-app permission prompt and [README](README.md) with instructions and screenshots for macOS 27.3's **System & App Protection Override** flow.

## [1.3.0] — 2026-12-07 "Custom Keyboards⌨️"

### New Features

- **Profile/Keyboard Editor** — Profiles now include an editor with keyboard palette tabs. Map custom IPA symbols and diacritic clusters (like `s̪` or `t͡s̪`) onto the keys you choose (including the *Shift* layer)
- **Quick Keyboard Switching** — Switch between **Default IPA** and other profiles from the menu bar **Keyboard** submenu or the keyboard pill in the palette.

### Improvements

- **Faster Search & Charts** — Precomputed symbol lookups and search keywords so filtering and chart rendering avoid re-scanning the database on every keystroke or render.
- **Others** — Migrated theme, profile, recents, and hover state to `@Observable` (`ThemeManager`, `ProfileManager`, `RecentsManager`, `HoverState`). Pressing `Escape` while recording a custom shortcut now cancels recording.

## [1.2.0] — 2026-10-13 "TIPA Tips 🍂"

### New Features

- **TIPA Integration** — Just in time for term papers! Tooltips now display LaTeX `\textipa{...}` commands for the `tipa` package.
- **Customizable Tooltip Details** — Relatedly, you'll find a Settings section that lets you toggle tooltips (Keyboard shortcuts, Unicode `U+XXXX` numbers, and LaTeX `\textipa` commands).
- **Copy and Paste** — Right-clicking any IPA symbol now gives instant options to copy either the character itself or its `\textipa{...}` LaTeX command directly to your clipboard. You can also toggle an option in Settings to copy clicked symbols to your clipboard instead of (or in addition to) direct insertion at cursor.

### Improvements

**Minor visual things:**
- The palette window's title bar is blended and Liquid Glass-y.
- Renamed icon settings to positive "Show" language ("Show Dock Icon" and "Show Menu Bar Icon"), both enabled by default.

### Bug Fixes

- **Accessibility & Input Monitoring Permissions** — Fixed permission preflight and event tap creation so global shortcuts and cycling work reliably on macOS 27.2 Golden Gate.
- **Fixed Double-Typing** — Some event tap duplication that was causing symbols to insert twice; this should be fixed now.

## [1.1.1] — 2026-09-07 "Fall housekeeping" *(updated post-release)*
- Replaced Sparkle auto-installer with a lightweight built-in update checker (opens GitHub releases page) — interim solution until Developer ID signing is set up

## [1.1.1] — 2026-09-07 "Fall housekeeping"
### Changed
- Refactored codebase: SettingsView, ShortcutRecorder, and IPAContextMenu in separate files
- Replaced duplicated context menu blocks with a shared `.ipaContextMenu()` modifier
- Replaced raw `NSNotification.Name` string literals with typed notification name constants
- Diacritics tab content now has a fixed max-width, consistent with other tabs
- "Show Menu Bar Icon" toggle renamed to "Hide Menu Bar Icon" for consistency with "Hide Dock Icon"
- Added "Restart" option to the menu bar menu
### Fixed
- Bug-fix for Sparkle framework
- Corrected velar approximant IPA symbol from ɯ to ɰ
- Fixed substring matching to only apply to multi-codepoint symbols (prevents false matches on affricates like t͡ʃ)


## [1.1.0] — 2026-03-17 "Saint Patrick's Day Update ☘️"

### New Features

- **Customizable Search Profiles** — Create named subsets of IPA characters (like "playlists") to filter the Search tab. Add symbols to a profile by right-clicking any IPA button. Manage profiles in Settings.
- **All Diacritics Mapped** — Every diacritic in the chart now has a keyboard shortcut, including previously missing ones: advanced/retracted (⇧⌥Z), raised/lowered (⇧⌥K), ATR/RTR (⇧⌥A), laminal (⇧⌥D ×3), linguolabial (⇧⌥B), pharyngealized (⇧⌥P), mid-centralized (⇧⌥G)
- **Shift + Option Cycling** — Secondary shortcuts (`Shift + Right Option`) now cycle through multiple characters just like primary shortcuts, instead of only outputting a single fixed character
- **Tie Bar on Affricates** — `⌥T` (×3/4) now inserts canonical `t͡ʃ` and `t͡s` with tie bar; `⌥D` (×4) inserts `d͡ʒ`

### Improvements

- **Diacritics Tab Redesign** — Section headers now match the Tones tab style (UPPERCASED bold headers, `VStack`-based rows, pixel-perfect dividers). ʱ (breathy-voice aspirated) added to the chart
- **Tone & Word Accent Rows** — Hovering anywhere in a level-tone row now shows a tooltip and allows clicking to insert the diacritic. The tone bar letter (˥˦˧˨˩) retains its own separate hover/click/tooltip
- **Unicode-Aware Tooltips** — Characters not in the database now show their official Unicode scalar name (e.g. "Modifier letter small h with hook") instead of "Unknown"
- **Chart Label Colors** — Consonant and Vowel chart column/row headers now use the active theme accent color instead of hardcoded green/blue
- **Pinker Pink** — The pink accent color is now a true bubblegum magenta instead of the previous red-leaning pink
- **Dotted Circle Detection** — Preview circles (◌) are now shown for all appropriate diacritics using Unicode category detection, including modifier letters like ʰ ʱ ʲ ʷ ˠ ˤ ˞ that were previously missing the circle
- **Better Cell Height** — Diacritic cells have more vertical padding so descending marks like ̼ don't clip the cell border
- **Font Coverage** — All symbol cells now use SF Pro (`.default`) instead of `.serif`, fixing invisible characters like the linking arc ‿ in the Search tab and elsewhere
- **Hover Text Shadow** — Accent-colored hover text now has a subtle black drop shadow for legibility over white backgrounds
- **Persistent Tab** — The palette remembers your last-used tab between sessions. `⌥Space` opens directly to Diacritics, Consonants, Search — wherever you left off

### Bug Fixes

- Fixed "English (Default)" label in profile menu — now just shows "English"
- Fixed layout overflow in Settings (profiles section now scrolls properly)
- Fixed content being pushed into the header area

---

## [1.0.1] — 2026-01-16

- Bug fixes and Sparkle updating

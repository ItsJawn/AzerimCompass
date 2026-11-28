# Azerim - Compass v1.2.1 — Typography Customization

- Added seven independent compass text styles with a dedicated settings section.
- Added a searchable font picker with native and optional LibSharedMedia fonts.
- Added manual font file path support for private addon fonts.
- Added per-element size (50–200%), outline, shadow and backdrop opacity.
- Added live text preview, slider resets, per-style reset and copy-to-all.
- Preserved theme defaults, text colors and saved settings; missing fonts fall back.
- No required dependencies or changes to the native minimap.

# Azerim - Compass v1.2.0 — Theme Expansion

- Added eight original game-inspired appearances: Gilded Edge, Frostforged,
  Imperial Relic, Frontier, Vaultline, Mojave Ranger, Wasteland and Skytrail.
- Retained Classic, Minimal and Minimal2 (eleven appearances total).
- Added a direct appearance picker in both the context menu and addon settings.
- Added theme-specific rails, marker layouts, palettes, typography, landmark
  glyphs, and aligned quest glow / arrival pulse textures.
- Frontier includes numerical ruler ticks; Wasteland includes spaced distance
  labels when objective names are enabled. Higher-priority labels win overlaps.
- New rails use neutral artwork with RGB tint; default colors use the selected
  theme palette. Existing custom colors are preserved and remain global.
- Preserved tracked quest highlighting, resource states, distance scaling/fading,
  density, focused marker edges, custom destinations, and existing settings.
- No new dependencies or native minimap changes. Existing Collection and resource
  modules remain unchanged.
- Original game-inspired artwork; no third-party game or mod assets bundled.
- Mock Lua regression and asset validation passed; live client appearance and
  font metrics (especially at extreme slider values) still require testing.

# Azerim - Compass v1.0.4

## Resource Tracking Update

- Added optional QuestieDB-powered herbalism and mining node tracking, with an adjustable 25–300 yard display range.
- Added live resource matching using the client's interaction target. Bright markers indicate a unique estimated match; faded markers indicate possible spawn locations.
- Improved matching accuracy with a fixed 20-yard candidate radius, independent of the game's requested interaction range.
- Added gold **Last seen** markers that remember recently matched nodes for up to 60 seconds, with elapsed time shown in the compass label and tooltip.
- Added a matched-only option to hide possible and last-seen locations.
- Added `(QuestieDB)` to both resource tracking categories in the context menu and addon settings.
- Integrated the shared Azerim Collection launcher and module settings, and added faction-specific flight master filtering (friendly and neutral only).
- Updated resource diagnostics (`/ac resources`) and documentation.

Resource tracking requires the optional QuestieDB addon and is disabled by default. Live matches are estimated, not exact live coordinates. Last-seen markers do not guarantee a node is still present. No minimap settings or interaction CVars are changed.

1.1.0 — VISUAL BEHAVIOR UPDATE
- Independent distance-based icon scaling, off by default. Icons smoothly
  scale from 115% nearby to 80% at their effective tracking range. The size
  multiplier uses the same category-specific distance fraction as fading,
  and combines with existing facing, tracked quest and matched resource bonuses.
- Distance-based fading remains independent and retains its existing behavior,
  including exemptions for focused destinations and the marker being faced.
- Marker density: All (default), Closest per type, or Closest only. Closest modes
  choose the nearest eligible ordinary marker(s) within the current field of view,
  after range and category filtering. Focused quests and pinned destinations
  retain their existing edge and visibility behavior in all modes. The existing
  resource candidate limit and 28-marker HUD cap remain in effect.
- Both controls are available in the right-click menu and addon settings, with
  hover explanations. Density cycles through the three modes. Visual-only
  changes do not trigger map rescans. /ac debug reports both settings.
- Existing saved settings and all three themes are preserved; no new dependencies,
  native minimap changes, or changes to resource matching or Collection integration.
- Targeted Lua mock tests passed for initialization, saved defaults, all density
  modes, range and field-of-view filtering, focused edges, stable ties, label
  selection, all 12 theme/toggle combinations, easing, resource states,
  matched-only filtering, and context menu bounds. Live-client appearance and
  performance still need verification.

1.1.1 — DISTANCE SCALING CUSTOMIZATION
- Added independent minimum (25–100%, default 80%) and maximum (100–200%, default 115%) distance scaling sliders in Immersive Navigation, with individual reset buttons.
- Changes apply live when distance scaling is enabled; fading and existing icon size bonuses remain independent.
- Saved settings retain the previous default appearance. No other feature changes.

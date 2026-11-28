AZERIM - COMPASS — 1.2.1
World of Warcraft: Forever (Interface 16001)

A Skyrim-inspired compass HUD with eleven customizable appearances, quest
tracking, animated objective-area highlighting, landmarks, and custom
waypoints. No required dependencies. Optional QuestieDB adds service and resource locations.

INSTALLATION
Extract the AzerothCompass folder into World of Warcraft/_forever_/Interface/AddOns/.
There should be an AzerothCompass.toc directly inside AddOns/AzerothCompass.
Enable Azerim - Compass on the character-selection AddOns list, then log in or /reload.
Upgrading: replace the existing AzerothCompass folder. The folder, TOC filename
and AzerothCompassDB SavedVariables name intentionally remain unchanged to preserve
settings. Do not install a second copy or delete the SavedVariables file.

USAGE
Right-click the compass to choose tracking categories or open settings.
Settings: Esc > Options > AddOns > Azerim - Compass.
Unlock the bar and left-drag its background to reposition it. Lock it when finished.
The compass tracks character facing, not free-look camera facing.
Focused markers (tracked quests and waypoints) remain at the edge when outside the field of view, if enabled.
Hover over an icon to see its label and straight-line distance in yards.
Snap to screen center is available in the right-click menu and addon settings.
When enabled, dragging still changes height but the bar snaps horizontally to center
on release. Existing saved positions are unchanged until snap is enabled.
Icons may overlap at their actual bearings, with higher-priority markers drawn on top.
Distance-based fading and icon scaling can be enabled independently. Marker density
can be set to All, Closest per type, or Closest only from either settings menu.
Closest modes use eligible markers currently in view, retaining focused destinations.
The existing 28-marker display cap remains. Player position sampling targets 60 Hz,
party positions 20 Hz, and drawing up to 120 Hz, subject to client frame rate.
Full map-pin scans retain the three-second/event-driven schedule.

COMMANDS
/ac or /ac settings or /azerothcompass — open Compass options
/azerim — open Azerim Collection
/azerim compass — open Compass options
/ac lock — toggle position lock
/ac center — toggle horizontal center snap (keeps vertical position)
/ac toggle — toggle the compass
/ac reset — reset position
/ac way 42.5 67.2 My waypoint — save a custom waypoint on the current map
/ac clear — clear that custom waypoint
/ac debug — print initialization errors, readable facing, map coordinates and available enabled map-pin counts
/ac minimal — toggle the original Minimal appearance
/ac minimal2 — toggle the new Minimal2 appearance
/ac style NAME — set an appearance directly (see keys below)
/ac preview — toggle fixed north preview (not live directions)
/ac help — command list

TRACKING
The native compass sources from v0.1.1 remain available. New service categories:
Auctioneer, Banker, Battlemaster, Innkeeper, Mailbox, Class Trainer, Profession
Trainers, Repair and Stable Master. Flight master map pins also have a database fallback.
Low-Level Quests filters only native available-quest pins identified as trivial.
Compass tracking is now fully independent of the minimap. The addon does not
change Blizzard minimap settings and exposes no minimap-control options. Players
can manage their minimap separately without affecting the compass UI.

OPTIONAL QUESTIEDB
Install the Forever release of QuestieDB with API contract 4 support in its own
AddOns/QuestieDB folder. Questie users may already have it. No hard dependency.
https://github.com/Questie/QuestieDB/releases
Service data uses the public LibQuestieDB.Npc, Object, Enum.npcFlags and ZoneDB API.
https://github.com/Questie/QuestieDB/blob/master/docs/api.md
The database is indexed incrementally once per login/reload; service pins are limited
by the Nearby service distance setting (default 350 yards) and current map. NPCs must
be marked friendly to your faction. Mailboxes use database name matching. Trainer
classification uses available flags and English trainer titles when necessary.
Database markers represent known locations, not real-time NPC positions. Coverage varies,
particularly for new Forever content, localized titles and mailbox data. Live herb,
mining, enemy and other engine-rendered minimap blips are not exposed as coordinates.
/ac debug reports provider status and pin counts.

APPEARANCE
Classic remains the default. Minimal keeps the thin metal strip with knotwork
end caps and floating icons. Minimal2 is a slimmer center-line presentation with
a faint center glow, understated marker placement and the current target label
presented above the bar. Right-click the compass and open the appearance picker, or use /ac style NAME.
/ac minimal and /ac minimal2 remain available as quick toggles. Bar opacity still
affects the decorative line treatment in Minimal and Minimal2. v0.4.0 adds Text
size and Glow intensity sliders so players can tune readability and visual impact
without changing the core layout. Existing position, size and saved settings are
preserved; old saved Minimal settings automatically upgrade to the appearance-mode
system.

TEST STATUS
Lua 5.4 mocked runtime tests passed for normal rendering, style switching, restricted
facing, menu/settings/map errors, optional provider service/mailbox markers, faction
filtering and native filter changes. Source avoids post-Lua-5.1 syntax. Tests are not
live client verification; real QuestieDB coverage, native textures and UI need testing.

0.2.2 TESTS
Five mocked Lua scenarios passed again. Additional assertions verify saved-position
migration, center snap and vertical dragging, free drag, simultaneous overlapping
markers and priority layering, and prompt marker movement. At simulated 144 FPS,
60 player samples and 6 map resolutions occurred over one second. Actual Forever
client performance and visual layering have not been measured in game.

Minimal2 TESTS
Mocked checks confirmed style migration from old saved variables, slash-command
style switching, menu/settings appearance cycling, and marker placement on the
Minimal2 center line without altering Classic or Minimal behavior. Visual balance
still needs real in-game verification and may need small polish after your test.

0.2.3
The marker corresponding to the current center label enlarges smoothly and is
drawn above nearby overlapping markers. Supertracked quest markers are orange
and slightly larger; other watched quests and waypoints retain their colors.
The compass (not the Blizzard minimap or world map) glows blue inside the active
quest objective area and pulses at entry and exit. It uses C_Minimap.IsInsideQuestBlob
and PLAYER_INSIDE_QUEST_BLOB_STATE_CHANGED, not estimated radii. Toggle Quest
objective area glow in AddOns settings. /ac debug reports native blob state.
If neither native source is readable the glow stays off. Live testing required.

0.2.4
Quest-area glow now uses three distinct appearance treatments: Classic has blue
panel borders and a subtle fill; Minimal lights the metal strip and knotwork
end caps; Minimal2 has a fine tapered line with a restrained center emphasis.
All retain the native quest-area entry/exit pulse. Icon size (50–200%, default
100%) scales all marker sizes relative to each appearance. Icon enlargement
when facing (0–100%, default +40%) adjusts the extra size of the center-label
marker; zero disables that effect. Tracked quests retain their orange color
and independent 23% base size bonus. Settings update live and persist.
Mocked Lua 5.4 tests passed for appearance switching while inside a quest area,
entry/exit fades, cap visibility, slider changes, default marker sizes, tracking
priority and saved-setting migration. Final visual appearance requires live testing.


0.3.0 — IMMERSIVE NAVIGATION
Edge distance and pulse (default on): the highest-priority off-screen focused
marker on each side shows a distance and gently pulses. The existing edge-marker
toggle still controls whether focused pins are shown off-screen.
Destination arrival pulse (default on): a gold animation and temporary arrival
label when crossing within 8 yards of a custom waypoint, native map waypoint, or
tracked quest turn-in. The destination must first be observed at least 18 yards
away; moving back outside that radius re-arms the effect. No waypoint is cleared
automatically. Blue quest-blob effects take precedence over the golden glow.
Ordinary quest objective pins do not trigger arrival; the native quest-area
state remains authoritative. Distances are straight-line, not route distances.
Focus mode (default off): dims other icons while a tracked quest is on the current
map; facing an icon partially restores its visibility.
Distance-based fading (default off): progressively dims non-focused icons
according to their tracking range. The icon being faced and focused destinations
are exempt. Overlap and priority rendering remain supported.
Landmarks: five independently selectable categories with original icon artwork:
towns/settlements, caves/mines, towers/forts, dungeon/instance entrances, and raid
entrances. Uses guarded C_EncounterJournal.GetDungeonEntrancesForMap,
C_AreaPoiInfo.GetAreaPOIForMap / GetAreaPOIInfo and C_Map.GetMapLinksForMap.
Classification uses available atlas names and best-effort English name matching;
unknown map POIs remain generic and unspecified instance types use the generic
instance entrance icon. Only native pins on the current map are used, not a
complete world landmark database. Some maps expose no pins; discovered instance
coverage and localized names may vary. No new dependency. Existing POI opt-outs
are inherited for the new categories on upgrade. All new toggles are in both
the context menu and settings. No additional high-frequency native map calls.

0.3.0 VERIFICATION
Lua 5.4 mocked runtime passed the 0.2.4 regression suite and new checks for
edge label/pulse, focus and distance fading, five landmark categories and generic
POIs, duplicate suppression, category toggles, arrival crossing/re-arm/clear,
missing landmark APIs, and blue glow priority. Live Forever testing remains
necessary, especially for actual landmark coverage and visual label placement.


0.4.0 — CUSTOMIZATION AND SETTINGS POLISH
The options panel has been reorganized into clearer sections: General, Appearance,
Immersive Navigation, and Tracking Categories. The layout is cleaner and easier
to scan without increasing on-screen clutter. The right-click quick menu was also
trimmed and regrouped so it focuses on high-value toggles and appearance changes.

New customization controls:
- Text size (80–150%, default 100%) scales the compass HUD fonts, including
  cardinal letters, the focused destination label, zone text and edge distances.
- Glow intensity (25–150%, default 100%) scales both the quest objective-area
  glow and the golden arrival pulse across all three appearance themes.

Minimap-coupled settings have been removed from the UI. Azerim - Compass no longer
exposes Follow minimap filters or any other option that changes how players manage
the minimap itself. Internal tracking categories remain under the addon's control
and stay visually independent from Blizzard minimap settings. Existing saved data
is preserved; obsolete followMinimap values are simply ignored.

0.4.0 VERIFICATION
Packaged on top of the live-tested 0.3.0 build. Code paths were updated for the
new settings layout, theme button placement, text-scale application, glow scaling
and minimap-independent category filtering. Live testing is still needed to verify
final spacing in the reorganized options panel and the practical feel of the new
Text size and Glow intensity sliders.


0.4.1 — CONTEXT MENU HOTFIX
Fixed overlapping footer buttons by deriving menu height from the category rows,
quick-option rows and dedicated footer. Added a separator above the footer.
No changes to tracking, compass rendering, saved settings or minimap behavior.


0.5.0 — FINAL QUALITY OF LIFE
- Show cardinal directions: hide or show the direction letters independently
  of numerical headings, ticks, zone names and markers. Default: on.
- Click-through mode: settings only, default off. Disables mouse interaction
  with the entire compass including markers. Open /ac to restore interaction.
- Colors: five native color picker swatches for bar tint, direction letters,
  actively tracked quests, quest area glow and arrival pulse. White bar tint
  preserves the original art; dark texture pixels remain dark. Cancel restores
  the previously selected color. All colors persist account-wide with the other
  settings. Existing defaults are unchanged; Reset all settings restores colors.
- All ten numeric sliders have an individual refresh-icon reset button. Hover
  for the default value; other settings are unaffected. Settings and tracking
  checkboxes, appearance control, sliders and color swatches have tooltips.
- Shift-left-click a fixed-location marker to save a custom compass-only
  destination from its known map coordinates. No additional ID or database is
  required; the pin replaces the prior addon custom waypoint and remains
  focused. /ac clear removes it. Moving party members and quest objective area
  pins are excluded; native waypoints, quest tracking and minimap settings are
  never changed by this action. The normal right-click menu is unchanged.
- No first-time setup window or minimap control added.

0.5.0 VERIFICATION
Lua 5.4 mocked runtime regression checks passed for three themes, previous
navigation features, new settings and saved-color validation, all ten reset
buttons, live picker callbacks and cancel, click-through, direction visibility,
marker pinning and stale-map prevention. Native color picker behavior, font
and tooltip appearance, and mouse passthrough still require in-game testing.


0.9.0 — RELEASE CANDIDATE
Public branding: Azerim - Compass. Existing folder, saved settings and slash aliases
are retained. /azerim is a new alias. No new gameplay features or dependencies.
Renderer caches marker texture and tint per display slot; arrival scans use only
eligible focused pins and reuse scratch storage. Idle glow avoids redundant UI
writes. Optional QuestieDB discovery retries at most once per second until found,
then stops after indexing. Obsolete minimap preference reads removed; native
icon artwork lookup is event-driven. No minimap mutation. Map loss clears party
positions and dimensions; visibility recovery refreshes position. Unreadable facing
hides pins and the glow, without attempting to bypass native restrictions.

Release verification: Lua 5.4 mocked runtime tests passed for the v0.5 regression
suite plus restricted-facing, missing-map, combat hide/show, optional provider
with faction filtering and native icon lookup independent of minimap preferences.
10-second synthetic test at 144 FPS with 200 quest pins and stable facing (median
of three runs): v0.5.0 337.47 ms vs v0.9.0 297.68 ms process CPU time. Texture
setter calls 33,600 vs 0 after warmup; color setter calls 38,400 vs 0. Both builds
performed 613 position samples, 67 map resolutions and 3 scans. Retained mock heap
growth after collection 1.52 vs 0.79 KiB. These are simulator measurements only,
not WoW FPS, addon memory or in-game CPU measurements. Actual client testing,
QuestieDB data coverage, combat taint and long-session profiling remain open.


0.9.1 - BRANDING
Added the official transparent compass icon to the addon list via IconTexture.
No functional or saved-variable changes. Fully restart WoW after installing.


1.0.0 — OFFICIAL RELEASE
Promotes the v0.9.1 build to its first public release, with the official icon,
all existing features and the same SavedVariables identity. No functional
changes from v0.9.1. Release package metadata and documentation updated.
Supports Forever Interface 16001; other clients are not verified.


1.0.1 — COLLECTION AND FACTION FILTERING
- Embedded Collection API 1 revision 4, including its unmodified UI, assets,
  and shared native AddOn Compartment launcher. /azerim opens the Collection;
  /azerim compass or /ac opens Compass settings. No minimap button is added.
- Real Compass module card exposes enable/disable and settings outside combat.
  No Minimap positioning adapter is registered: no cross-addon bearing or
  position integration is implemented here.
- AzerothCompassDB is unchanged; AzerothCompassCollectionDB is separate and
  stores the Collection window layout when Compass owns the shared window.
- Native flight masters now show only known friendly and neutral nodes,
  including undiscovered ones. Unclassified faction values are omitted rather
  than guessed; /ac debug reports excluded opposing and unknown counts.
  Existing faction-filtered QuestieDB fallback remains; it cannot restore a
  location explicitly classified as opposing by native data.
- Gathering nodes are not included. Known node coordinates could be supplied
  by an optional database in a future build; live resource blips are not read.
- The shared launcher requires the native AddOn Compartment API. /azerim is
  the fallback. Keep all Azerim embedded copies on the same kit revision.
- Fully restart WoW to load the new files. Native UI, launcher and actual map
  faction metadata still need live verification.


1.0.2 — EXPERIMENTAL RESOURCE TRACKING
- Optional QuestieDB contract 4 provider for herbalism and mining spawn points.
  Enable either category in the right-click menu or settings; both default OFF.
  A curated English name list of classic resources is resolved through the public
  Object.IdsByName and Object.spawns APIs (Get fallback); no spawn database is
  bundled. Coverage of Forever-specific nodes and non-English names is not
  guaranteed. Area IDs use the existing QuestieDB ZoneDB UI-map mapping.
- Resource tracking distance: 25–300 yd, default 150 yd, limited by overall
  tracking distance. Includes an individual slider reset. Maximum 24 nearby
  resource candidates, still subject to the existing 28-marker HUD cap and FOV.
- Faded markers are possible spawns, not evidence of a live node. The current
  softinteract GameObject GUID supplies a readable exact object ID, when exposed.
  Only a unique matching database point within max(35 yd, configured interaction
  distance + 5 yd) is brightened; if that envelope exceeds 100 yd, no match is
  promoted. This is an experimental heuristic, not measured client detection
  range or direct object position. A unique match can still be incorrect if
  database coverage or coordinates are incomplete. Multiple matches remain
  unverified. No match is persisted; refresh every 0.2 sec while HUD is visible.
- "Only show matched resources" hides all unverified locations. A missing object
  is not evidence of despawn. Native interaction targeting must already be enabled
  to get live matches. No CVars, minimap preferences or protected data are changed.
- /ac resources prints index counts, current map, detected object name and ID,
  candidate count, closest matching coordinate distance, and match status.
  /ac debug also includes resource status. Initial indexing is incremental and
  only starts if either resource category is enabled. No new required dependency.
- Collection kit and faction filtering from 1.0.1 remain unchanged. Existing saved
  settings are preserved. Fully restart WoW after installing (new Lua and art).
- Lua 5.4 mock tests passed for the 1.0.1 integration/faction suite, resource
  indexing and map conversion, deduplication, unique and ambiguous matches,
  missing/restricted GUIDs, disabled categories, map isolation and actual marker
  renderer on all three themes. Live client coverage, precision, settings visuals
  and real performance remain to be tested.

1.0.3 — EXPERIMENTAL RESOURCE MATCHING HOTFIX
- Fixed 35-yard candidate window, independent of the requested native interaction
  range. A single exact-ID candidate inside this window is an estimated match,
  not a measured live position. Multiple candidates inside remain unverified.
  An object beyond the window could still be the one detected by the client;
  the window is an experimental assumption, not proof of identity or distance.
- /ac resources now reports requested client range and the second-nearest
  same-ID spawn distance in addition to existing diagnostics. These are database
  distances, not live range measurements. No native CVars are written.
- No Collection, faction, UI layout, or SavedVariables changes.


1.0.4 — RESOURCE TRACKING UPDATE
- Herbalism and mining tracking are now officially included, with optional
  QuestieDB (contract 4) required for those categories only. Both remain off
  by default; the menu and settings explicitly label them (QuestieDB).
- Fixed 20-yard candidate radius, independent of requested interaction range.
  Unique exact-ID matches are estimated locations; ambiguous matches remain
  unverified. This radius is a heuristic, not a measured client limit.
- Gold last-seen icons remember estimated matches for up to 60 seconds after
  the last live detection. The label and tooltip show elapsed seconds.
  Memory is session-local, cleared on map changes or disabling tracking,
  and never implies a node is still present. Expired markers return to faded
  possible locations. Matched-only mode remains strictly current matches.
- Resource range remains 25–300 yd (default 150); live detection is limited
  by readable soft-interaction data. No interaction CVars or minimap settings
  are modified. /ac resources remains available for troubleshooting.
- Existing saved settings and Azerim Collection embed kit are preserved.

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

1.2.0 — THEME EXPANSION
Choose an appearance directly in the right-click menu or addon settings.
Style keys for /ac style NAME:
 classic = Classic; minimal = Minimal; minimal2 = Minimal2
 edge = Gilded Edge (EdgeUI-inspired); nordic = Frostforged (Nordic UI-inspired)
 imperial = Imperial Relic (Oblivion-inspired); frontier = Frontier (New World)
 vaultline = Vaultline (Fallout 3); ranger = Mojave Ranger (New Vegas)
 wasteland = Wasteland (Fallout 4); horizon = Skytrail (Horizon-inspired)
The new themes have custom rail geometry, icon families and aligned pulse masks.
Existing global color preferences are retained. White compass bar tint and the
original direction-color default select each theme's native palette; other colors
are applied directly. Quest, arrival and resource states keep semantic coloring.
Wasteland shows extra spaced distance labels when objective names are enabled;
Frontier includes numerical ruler ticks. The numerical heading setting controls
the central heading separately. No enemy radar or new tracking sources are added.
All assets are original, drawn for this addon. References and community feedback:
https://www.nexusmods.com/skyrimspecialedition/mods/130983
https://www.nexusmods.com/skyrimspecialedition/mods/49881
https://www.nexusmods.com/skyrimspecialedition/mods/64249
https://www.reddit.com/r/skyrimmods/comments/1l6sjs5/
https://www.newworld.com/en-us/game/releases/june-part-1
https://www.newworld.com/en-us/game/releases/march-update-heart-of-madness
https://www.reddit.com/r/oblivion/comments/1sa2giq/remaster_stuff/
https://www.reddit.com/r/falloutnewvegas/comments/nern9r/
https://www.nexusmods.com/fallout4/mods/52549
https://www.nexusmods.com/fallout4/mods/110462
https://blog.playstation.com/2022/02/10/accessibility-features-in-horizon-forbidden-west/

1.2.1 — TYPOGRAPHY
Open /ac, click Typography next to Appearance, or scroll to Typography.
Choose a text element, then pick a font. Theme default follows the active appearance.
Font picker lists native fonts and fonts registered by enabled addons through
LibSharedMedia-3.0, if installed. No library is required. Private fonts can be
selected by entering their actual .ttf/.otf path under Fonts or Interface/AddOns.
Missing fonts fall back to the theme without deleting the saved selection.
Size is relative to the theme base size and global Text size. Outline controls
visual weight (not synthetic bold); select a bold font variant for true bold.
Shadow and background opacity are optional per element. Reset a slider or the
selected text style; Copy style to all text applies the selected values globally.
Existing text colors and theme presets remain unchanged until customized.

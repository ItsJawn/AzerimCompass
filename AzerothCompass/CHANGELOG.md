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

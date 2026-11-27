AZERIM COLLECTION | Embedded development kit | API 1 / revision 4

This is a reusable component, not a separate installable WoW addon. It has no TOC
of its own. Copy Collection/ into any Azerim addon folder. No Minimap code or map
assets are required. For a new host named AzerimExample, append these entries to
its existing TOC (keep all its current files and SavedVariables):

## SavedVariables: ExistingExampleDB, AzerimExampleCollectionDB
Collection\Core.lua
Collection\UI.lua
Collection\Launcher.lua
ExampleAdapter.lua

Use the real addon folder name for the CollectionDB variable. Do not create a
second SavedVariables directive if one already exists. Load the example's actual
module adapter after its settings callbacks exist. Adapter.example.lua is a
reference template, not an executable module; do not list it in a TOC as-is.

If updating from Collection revision 2, remove its old AzerimHome.lua TOC entry
and file, migrate any icon references from Media/Collection/ to Collection/Assets/,
and retain the addon-specific SavedVariables. Update all embedded copies together.

Core.lua: singleton registry, public capability interface, slash routing.
UI.lua: host-owned window, styling, resizable layout, card formatting.
Assets/: shared brand marks and two small UI textures.
API.txt: registration and compatibility contract.
Adapter.example.lua: sample callback-based registration.

Open /azerim for the collection, /azerim <module-id> for registered module settings.
The first compatible loaded copy owns the shared UI; duplicate copies do not
replace it. Window size/position is saved only in that host's CollectionDB.
Individual modules are responsible for their own controls, data, and safeguards.

Window: drag the header to move, drag the lower-right grip to resize. 470x390 to
1100x900 UI-unit bounds; scroll when content exceeds the viewport. Existing module
controls are outside-combat only. No background Collection refresh while hidden.
The UI and resize behavior need live client confirmation.

Native AddOn Compartment launcher (revision 4):
Launcher.lua registers one Azerim Collection entry with the shared gold compass icon.
It uses the native AddonCompartmentFrame:RegisterAddon API when available.
Do not add AddonCompartmentFunc TOC entries per module: that would duplicate the launcher.
The launcher is shared by API-1 hosts, including older compatible hosts loaded first.
No new SavedVariables or dependencies; no minimap button is created.
If the native API is unavailable, /azerim continues to work. Third-party drawers
that do not collect native compartment entries are not supported by this launcher.

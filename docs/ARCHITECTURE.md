# Architecture

How Play The Game Tools is laid out, how a module is built, and where the
shared functions live. Start here before adding a feature: most of what a new
module needs already exists (see the [function index](#function-index)).

## Two addons in one download

| Folder | Loads | Holds |
|---|---|---|
| `PlayTheGameTools/` | at login | everything that runs during play: shared code, the 16 modules, their displays and windows, media |
| `PlayTheGameTools_Options/` | on demand (`## LoadOnDemand: 1`) | the settings window: every settings page, search, Home, profiles, previews, the Edit Mode bar and the reload prompt |

Nothing of the options addon runs until a player opens settings (`/ptg`, the
Game Menu button, a **Settings** button, the Quick Action Keyring settings jump)
or enters Edit Mode. `Shared/Runtime/Settings.lua` loads it, the same way
Blizzard's `AddOnUtil.LoadAddOn` does: an addon the player unticked is enabled
just long enough to load and the choice is restored; a missing folder prints a
reinstall line. Settings never open during combat (the request waits for
combat to end) and close when combat starts.

The options addon keeps no data. It works on the main addon's table, handed
over through the LibStub library `PlayTheGameTools-Core` by name
(`Framework/Bootstrap.lua`); every other options file starts with
`local addon = select(2, ...).addon`. Settings are saved by the main addon in
`PTGToolsDB`. `/ptg` is the only slash command.

## Layers

```
PlayTheGameTools/
├─ PlayTheGameTools.toc
├─ Bindings.xml
├─ Libs/                LibStub, CallbackHandler-1.0, LibSharedMedia-3.0
├─ Shared/
│  ├─ Runtime/   Edition, Core, Database, Lifecycle, Categories, Settings, Reload,
│  │             Feedback, VersionCheck, GlobalSettings, Boot, ReleaseMetadata
│  ├─ Profiles/  Codec, StyleReset, Validation, Manager
│  ├─ Placement/ PositionManager, Positioning, FrameAnchors, Highlights, EditMode,
│  │             DisplayModes, PreviewStates
│  ├─ Media/     Media, MediaCatalog, MediaDiscovery
│  ├─ Style/     Theme
│  ├─ Kit/       Widgets, Pages, Select, SectionTabs, BrowserWindow, Motion, Dialogs,
│  │             KeyBindingCapture, Border, IconKit
│  └─ Forever/   GameMenuAccess
├─ Modules/<Name>/      one folder per module (below)
└─ Media/               fonts and textures; paths are saved in profiles, never rename

PlayTheGameTools_Options/
├─ PlayTheGameTools_Options.toc
├─ Framework/           Bootstrap, Window, Navigation, Search, Home, Profiles,
│                       GlobalSettings, Previews, ModeLayout, ModePlans, Chips,
│                       Reload, EditModeWindow
└─ Modules/<Name>/      Settings.lua (+ extra pages), same folder names as the modules
```

Rules, checked by `tests/structure.py`:

- `Shared/` never names a module's table. Modules plug into Shared (registry,
  validation hooks, position manager), not the other way round.
- Gameplay code reaches the settings window only through
  `Shared/Runtime/Settings.lua`. The few guarded calls left (Edit Mode bar,
  Combat Timer's colour picker) are counted and may only go down.
- No file keeps its own copy of a helper in `Shared/Runtime/Core.lua`.
- Every options file starts with `local addon = select(2, ...).addon`.

## Load order

`PlayTheGameTools.toc` lists `Shared/Runtime/Edition.lua` first (it blocks the
wrong client before anything else runs), then `Core.lua`, the libraries and
every Shared file, then one line per module manifest
(`Modules\<Name>\<Name>.xml`), and `Shared/Runtime/Boot.lua` and
`ReleaseMetadata.lua` last. Files only define functions and tables while they
load; the addon starts on `ADDON_LOADED` (`Boot.lua`): saved settings,
`RegisterModule` order, `OnInitialize`, the saved switch (`OnEnable`).

New files need a full client restart; edits to existing files load on `/reload`.

## A module

```
Modules/TrinketSwap/
├─ TrinketSwap.xml   the files in load order (<Script file="..."/> lines only)
├─ Init.lua          who the module is: its table, alias, RegisterModule,
│                    saved-settings hooks
├─ Driver.lua        what it does: settings changes, events, OnEnable/OnDisable
└─ Display.lua       its frames (other modules add Data, Window, Menu, ... files)
```

`Init.lua` loads right before `Driver.lua`, after any data file the
declaration reads. Every later file starts with `local M=addon.<Name>`.

```lua
-- Init.lua
local _,addon=...
if not addon.Edition or addon.Edition.name~="Forever" then return end
local M={title="Trinket Swap",category="combat",defaultEnabled=false,
    configDescription="Shown under the page title in settings.",
    searchAliases={"trinket"}}             -- extra words settings search finds
addon.TrinketSwap=M
addon:RegisterModule("trinketSwap",M)      -- the ID is the saved key: never rename it
-- Saved settings check (Shared/Profiles/Validation.lua).
function M.ValidateProfile(db) M.Initialize(db) end
```

Module table fields: `title`, `category` (a group from
`Shared/Runtime/Categories.lua`), `defaultEnabled`, `description` /
`configDescription`, `searchAliases`, `openLabel` (a page-header button that
calls `M:OpenWindow()`), `supportsAnchoring`, `classIcon`.

Hooks, all optional, called by `Shared/Runtime/Lifecycle.lua` and
`Shared/Placement/DisplayModes.lua`: `OnInitialize`, `OnEnable`, `OnDisable`,
`SetEditMode(on)`, `SetPreviewMode(on)`, `OnCombatStateChanged(inCombat)`,
`OnConfigClosed`.

Saved settings: `M.db` is the module's table in the active profile. Fill
defaults and assert on bad data in `M.Initialize(db)` (pure: no frames, no game
calls; it also runs on detached copies for imports and exports), and expose it
as `M.ValidateProfile(db, modules)`. `M.CheckProfile(db, modules)` runs after
the whole profile matched the defaults template. Change settings through
`M:SetOption(key, value)`, which validates, writes `self.db`, refreshes the
display and calls `addon:RefreshSettings()`. Never reset saved settings;
unknown keys stay where they are.

The module's settings page is
`PlayTheGameTools_Options/Modules/<Name>/Settings.lua`, which defines
`M:CreateConfigPage(parent)` with `W.Page`: `page:Section`, `page:Row`,
`page:ToggleGrid`, `W.Slider`, `W.Exclusive`, `W.Select`, then
`page:Finish()`. Pages are built the first time they are opened.

## Adding a module

1. Create `Modules/<Name>/` with `Init.lua`, `Driver.lua` and `<Name>.xml`
   listing them; add `Modules\<Name>\<Name>.xml` to `PlayTheGameTools.toc`
   (before `Shared\Runtime\Boot.lua`).
2. Add `PlayTheGameTools_Options/Modules/<Name>/Settings.lua` and list it in
   `PlayTheGameTools_Options.toc`.
3. Use the shared functions below instead of writing your own.
4. Add `tests/<name>.py` (see `tests/harness.py`), then run
   `python tools/run_tests.py`. Refresh the API list with
   `python tests/api_snapshot.py --update` and commit it.
5. Add `docs/<NAME>.md` (what it does, APIs used with their Forever source,
   saved data, manual checks) and a line in [FEATURE_REGISTRY.md](FEATURE_REGISTRY.md).

## Function index

Need to... | Use | Lives in
---|---|---
Read a game value that may be secret | `addon.Core.IsPublic(v)` | `Shared/Runtime/Core.lua`
Check a readable number | `addon.Core.Number(v, low, high)` (bounds optional), `addon.Core.Finite(v)` | `Shared/Runtime/Core.lua`
Call an API that may be missing or raise | `addon.Core.Call(fn, ...)`, `addon.Core.Truthy(fn, ...)` | `Shared/Runtime/Core.lua`
Check combat | `addon.Core.InCombat()` | `Shared/Runtime/Core.lua`
Register a module or a sidebar group | `addon:RegisterModule(id, M)`, `addon:RegisterCategory(id, {title, icon})` | `Shared/Runtime/Lifecycle.lua`, `Categories.lua`
Turn a module on or off | `addon:SetModuleEnabled(id, on)` | `Shared/Runtime/Lifecycle.lua`
Validate saved settings | `M.ValidateProfile`, `M.CheckProfile`; `addon.ProfileValidation.Bounds/Choice` | `Shared/Profiles/Validation.lua`
Settings shared by every module (fonts, textures, borders) | `addon.Media:GetDisplayFont(appearance)`, `:PaintSurface(texture, color, opacity, scope)`, `:GlobalStyle(kind, scope)`, `:BindInterfaceFont(fontString, fontObject)` | `Shared/Media/Media.lua`
A display's own font, outline, texture, border or sound choice | `addon.Media:ResolveFontKey(key)`, `.OUTLINES` / `:OutlineFlags(id)`, `:DisplayTexture(key, scope)`, `:IsFontKey/IsTextureKey/IsBorderKey/IsSoundKey(key)`, `:PlaySoundKey(key)` | `Shared/Media/Media.lua`
Bundled textures by key | `addon.Media:GetTexture(key)`, `:ApplyTexture(texture, key)` | `Shared/Media/Media.lua`
Borders on a display | `addon.Border.Create/Apply/Render` | `Shared/Kit/Border.lua`
Icons and glows on reminder bars | `addon.IconKit.Snap/Glow/Paint/Stop` | `Shared/Kit/IconKit.lua`
Put a display on screen, movable and stylable in Edit Mode | `addon.PositionManager:RegisterElement(id, frame, options)` or `:RegisterModuleDisplay(id, frame, module, options)`; `:StyleView`, `:StyleFontSize`, `:StyleBackground` | `Shared/Placement/PositionManager.lua`
Show sample data in Edit Mode or a preview | `M:SetEditMode(on)`, `M:SetPreviewMode(on)`; `addon.PreviewStates:Register(id, spec)` | `Shared/Placement/DisplayModes.lua`, `PreviewStates.lua`
Build a window, button, label or list | `addon.ConfigWidgets` (`W.BrowserWindow`, `W.Button`, `W.Label`, `W.Heading`, `W.Texture`, `W.Fill`, `W.Outline`, `W.Page`, `W.Select`, `W.Slider`, `W.Exclusive`, `W.Popup`) | `Shared/Kit/`
Appearance rows on a display's settings page (choosers, sliders, color swatches, switches, text field, button), page tabs under the preview | `W.StyleRows(page, can)` (with `:Window` for a slider + color + Test row), `W.PageTabs(page, tabs)`, `W.ColorSwatch`, `W.DisplayFontChoices/DisplayTextureChoices/DisplayBorderChoices/OutlineChoices/SoundChoices` | `PlayTheGameTools_Options/Framework/StyleRows.lua`
Colours of the interface theme | `addon.InterfaceTheme` (settings surfaces), `addon.Theme` (displays) | `Shared/Style/Theme.lua`
Close with Escape, one window at a time | `addon.Dialogs:Register(frame, {kind, group})` | `Shared/Kit/Dialogs.lua`
Animate settings UI | `addon.Motion:Start(key, spec)` | `Shared/Kit/Motion.lua`
Let the player set a key binding | `addon.KeyBindingCapture.New(...)` | `Shared/Kit/KeyBindingCapture.lua`
Class colour with the player's overrides | `addon.GlobalSettings:GetClassColor(class)` | `Shared/Runtime/GlobalSettings.lua`
Ask for a reload | `addon.ReloadManager:Request(key, reason)`, `:Clear(key)` | `Shared/Runtime/Reload.lua`
Print a chat line that respects combat | `addon:PrintAction(message, key)`; an automation result: `addon:PrintAutomation(message, key, detail)` (money via `addon:FormatMoney(copper)`) | `Shared/Runtime/Feedback.lua`
Open settings, on a page | `addon:OpenSettings(pageId, section)`; refresh after a change: `addon:RefreshSettings()` | `Shared/Runtime/Settings.lua`
Add an icon to the Quick Action Keyring | `addon.QuickActions:AddAction(id, spec)`, `:UpdateAction`, `:SetAvailable`, `:SetActive` | `Modules/QuickActions/Driver.lua` ([details](QUICK_ACTIONS.md#adding-an-icon))
Profiles (create, import, export) | `addon.ProfileManager` | `Shared/Profiles/Manager.lua`

## Combat safety and Forever rules

- Secure frames are created, shown, moved and resized only out of combat;
  queue layout work until `PLAYER_REGEN_ENABLED`.
- Check every value read from the game with `addon.Core.IsPublic` before
  comparing or saving it.
- Use only APIs documented in Blizzard's Forever UI source; record the source
  in the module's doc and in [API_COMPATIBILITY.md](API_COMPATIBILITY.md).
- Module IDs, `PTGToolsDB`, frame names, the `PTGTOOLS_QUICK_ACTIONS` binding,
  media paths and the profile format are compatibility identifiers.

## Tests

`python tools/run_tests.py` runs every file in `tests/` against the real TOCs
under a Lua 5.1 WoW mock (`tests/harness.py`); `C_AddOns.LoadAddOn` runs the
options addon's files. `tests/api_snapshot.py` records every public name, after
login and after settings open; `tests/structure.py` checks the layer rules.
Mock tests do not establish native behaviour: in-game checks are listed in each
feature doc and in `TESTING.md`.

## Not done yet

- Optimizations' logic (fast loot, error text, camera distance, `/rl`, `/kb`)
  still lives in `Shared/Runtime/GlobalSettings.lua` beside class colours; it
  belongs in `Modules/Optimizations/`.
- Four files are over 900 lines (`Modules/BuffReminders/Display.lua` and
  `Driver.lua`, `Modules/QuickActions/Driver.lua`,
  `PlayTheGameTools_Options/Modules/BuffReminders/Builder.lua`) and should be
  split by job; `tests/structure.py` lists every file over 400 lines.
- Modules keep their own "after combat" queues and event frames; a shared
  helper would replace them.

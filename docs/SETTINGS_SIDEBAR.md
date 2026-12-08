# Settings sidebar, Home and Optimizations

Forever only. Designed in the "PTG Sidebar Regroup" artifact (rounds 1–5) and
built on branch `feature/sidebar-regroup`. Mock-tested; **native confirmation is
pending**. New TOC files and textures: restart the client once, then `/reload`
works for later Lua changes.

## What changed for players

- **Grouped sidebar.** Home at the top, then five groups, each a drawn icon and
  its name flush left with its modules indented below and joined by faint
  branch lines. Settings (a gear) is pinned at the bottom. Groups, in order:
  - **Combat:** Combat Timer, Threat Meter, Trinket Swap.
  - **Buffs & Reminders:** Buff Reminders, Campfire Monitor.
  - **Questing & Leveling:** Class Training, Experience Bar, Loot Sparkles.
  - **Professions:** Cooldown Profits, Profession & Food Bars.
  - **Utility:** Automation, Guild, Map Labels, Optimizations, Quick Action Keyring.
- **On and off.** Each module row ends in a gem socket: an empty socket when the
  module is off, a set gem when it is on. Names have three brightness steps: the
  open page is lit, other modules that are on sit back a step, and modules that
  are off are muted. Selection wins, so an off module you open still reads lit.
- **Where you are.** The trunk from the group icon down to the open module and
  that module's branch turn gold (the "lit path"), and the group icon takes the
  accent. The page header starts with the title; the sidebar already names the group.
- **Folding.** The faint plus at the right of a group (on the same vertical line
  as the sockets) folds or unfolds that group only, and spins when clicked. A
  group's name shows only that group (the others fold); clicking the same name
  again unfolds them all. Picking a module never folds anything; search, a Home
  chip or a link opens the group it lands in. Folds last for the session.
- **Header.** Search sits in the window header over the page column; results
  unfold below it and the sidebar stays. Module results name their group. The
  header button is **Edit Mode** again (was Layout), and the editor bar title,
  hints and the Trinket Swap page button say Edit Mode too.
- **Home.** What's new (from `addon.WHATS_NEW` in `Shared/Runtime/ReleaseMetadata.lua`),
  Your modules (each group's modules as chips; a click opens the page), Guild
  (name, rank, online count and message of the day; Open Guild or Guild
  settings), Profile (active profile and Manage profiles) and About (version,
  credits, bug reports, `/ptg`).
- **Opening.** The window reopens on the page you last used, also after a
  reload. It opens Home instead after the addon updates (What's new is marked
  **New**), when that page no longer exists or is not listed for the character,
  and on a new or reset profile.
- **Settings.** Appearance: **Theme** (Blizzard, Modern), **Font** and
  **Texture** (defaults for every display without its own choice; a choice asks
  for a reload), **Class colors**, **Animations**. Then **Profiles** and
  **Credits** (the Map Labels data-source notice). About moved to Home.
- **Optimizations** (Utility, on by default): Fast loot, Hide red error text and
  Camera distance, moved from Settings > Game with the same saved values. Off
  pauses all three without changing them (the camera keeps whatever the client
  has; nothing is written while paused).
- **Chat shortcuts** (Optimizations, second section): **/rl reloads the
  interface** and **/kb opens Quick Keybind Mode**, one switch each, both off
  by default; Optimizations off pauses them without changing them. See
  [Chat shortcuts](#chat-shortcuts).
- **mode theme retired.** A profile saved on mode opens in Blizzard; the saved
  value is not rewritten.
- **Motion.** Page entrance (header fades and rises 8 units over 220 ms, the
  body follows 70 ms later over 280 ms), branches drawing out on unfold and
  pulling back on fold, the lit path tracing to a newly opened module (within
  one group it never resets: the old branch pulls back, the gold runs up or
  down the trunk to the new row, then its branch draws out), the
  gem setting when a module turns on, the plus spinning and the search list
  unfolding. All answer a click; nothing moves on its own. **Settings >
  Appearance > Animations** turns them all off.

## Implementation

| Piece | Where |
| --- | --- |
| Groups (id, title, icon, order) | `Shared/Runtime/Categories.lua`; each module's `category` |
| Sidebar tree, sockets, folds, lit path | `PlayTheGameTools_Options/Framework/Navigation.lua` (`addon:CreateNavigation`) |
| One OnUpdate tween driver, Animations switch | `Shared/Kit/Motion.lua` (`addon.Motion`, `addon:AnimationsEnabled`) |
| Shell, header, page entrance, remembered page | `PlayTheGameTools_Options/Framework/Window.lua` |
| Header search and results list | `PlayTheGameTools_Options/Framework/Search.lua` |
| Home | `PlayTheGameTools_Options/Framework/Home.lua`, `addon.WHATS_NEW` |
| Optimizations | `Modules/Optimizations/Init.lua`, `PlayTheGameTools_Options/Modules/Optimizations/Settings.lua`, `Shared/Runtime/GlobalSettings.lua` (`G:Active`, `G:Refresh`) |
| Font and Texture defaults | `Shared/Media/Media.lua` (`GlobalStyle`, `DefaultDisplayFont`, `SetGlobalStyle`) |
| Icons and socket art | `tools/build_nav_textures.py` → `Media/Textures/Navigation/*.tga`, sources in `design/navigation/*.svg` |

- **Saved data.** Module IDs and existing settings are unchanged. New keys:
  `window.lastPage` and `window.seenVersion` (profile; strings, read defensively,
  never asserted) and `window.animations` (absent means on). `globalMedia.font`
  and `globalMedia.texture` are read again; `globalMedia.border` and
  `overrides` stay kept and unread. Category IDs are not saved; `timers`,
  `qualityOfLife` and `guildTools` retired.
- **Branch lines** are plain colour textures exactly one physical pixel thick
  (`PixelUtil.GetNearestPixelSize`), re-measured when the window opens or the
  UI scale changes, and drawn with pixel snapping off: snapping could round a
  one-pixel line at a fractional position to nothing (the centred trunk
  vanished in game), while an unsnapped one-pixel solid line always covers
  exactly one pixel. Branches run 16.5 units from the trunk. A line thinner than a pixel
  is rounded away by the client and does not draw; the first native test
  showed missing branches and brighter textured corners, so the last row now
  ends in an elbow drawn from the same lines. Pieces butt together and never
  overlap (overlapping translucent lines showed as bright knots), and each
  junction pixel belongs to the trunk with the branch starting beside it, so
  the gold path runs unbroken past faint branches; the trunk is
  centred under the icon at any scale and starts just under its glyph; and
  the elbow is softened by one diagonal pixel (the trunk stops two pixels
  short, the branch starts two pixels in).
- **Line strength** (`navLine`, `navLineActive` in Shared/Style/Theme.lua): faint
  everywhere (Blizzard 0.24, Modern 0.10), full strength (0.38, 0.16) in the
  active group, the one holding the open module or the only group left open.
  The lit path to the open module stays gold. Each line is a lit part and a
  faint part end to end, so the gold can stop partway along a line.
- **Fold state** is `addon.navigationFolds` (session only). Animations always
  start from that state, never from what a half-finished animation shows.
- **Forever APIs used**, checked in the `forever` branch of Blizzard's UI source
  (`Blizzard_APIDocumentationGenerated`): `Frame:SetClipsChildren`,
  `Texture:SetRotation`, `PixelUtil.GetPixelToUIUnitFactor` (guarded),
  `C_Club.GetGuildClubId`, `C_Club.GetClubInfo`, `C_Club.GetMemberInfoForSelf`
  (`guildRank`), `C_GuildInfo.GetMOTD`, `C_GuildInfo.GuildRoster`. Motion is
  driven by one OnUpdate while something moves, so it needs no AnimationGroup.
- **Chat shortcuts.** <a id="chat-shortcuts"></a>Saved as `globalOptions.slashReload`
  and `globalOptions.slashKeybind` (booleans, default `false`, filled in by
  `G:ValidateOptions`; nothing existing changes). `G:ApplyShortcuts` registers
  `SLASH_PLAYTHEGAMETOOLSRELOAD1`/`SLASH_PLAYTHEGAMETOOLSKEYBIND1` and their
  `SlashCmdList` entries while a switch and the module are on; off removes only
  entries that are still ours from `SlashCmdList`, `hash_SlashCmdList` and
  `hash_ChatTypeInfoList` (Blizzard's `SlashCommandsRegistry.lua` keeps these
  global so addons can unregister). `/rl` calls `C_UI.Reload` (else `ReloadUI`,
  which Blizzard's `/reload` calls). `/kb` does what Settings > Keybindings >
  Quick Keybind Mode does in the `forever` branch (Mainline
  `KeybindingsOverrides.lua`, loaded as `[Family]`): `SettingsPanel:Close(true)`,
  then `QuickKeybindFrame:Show()`. That frame is `protected="true"`
  (`Blizzard_QuickKeybind/QuickKeybind.xml`), so `/kb` refuses in combat with a
  chat line. Unknowns: when another addon also registers `/rl` or `/kb`, the
  one the chat box imports last answers; after ours is switched off, the other
  addon's command returns after a reload. Opening the frame from addon code
  instead of Blizzard's button has not been checked in game for taint.
- **Not done here.** `Shared/Kit/Widgets.lua` still carries branches for the retired
  mode theme that can no longer run, and the mode textures and `design/mode`
  sources remain (some, such as the logo and heading line, are used by every
  theme). Removing the unreachable code and mode-only art is a separate cleanup.

## Tests

`tests/window_shell.py` covers the grouped sidebar, sockets, lit path, fold
rules, page header, Home, the remembered page across reloads (including an update
and a missing page), the header search list, motion on the mock clock and
Animations off. `tests/global_settings.py` covers the new Settings page, the
Font/Texture defaults and Optimizations' pause. Run `python tools/run_tests.py`.

## In-game checks

1. **Navigation:** `/ptg`. **Action:** look at the sidebar top to bottom, then
   hover a module row and a group's plus. **Required state:** out of combat,
   after one client restart (new files). **Confirmation:** Home, then Combat,
   Buffs & Reminders, Questing & Leveling, Professions and Utility, each icon and
   name against the left edge, module names indented, faint branch lines with a
   the last branch turning off the trunk in a clean elbow (no gaps or brighter corners), sockets in one column with the plus centred on it, and
   Settings with a gear at the bottom; no scrollbar.
2. **Navigation:** `/ptg` → sidebar → Combat → Threat Meter. **Action:** click
   the row, then switch it off and on with the page header switch. **Required
   state:** out of combat. **Confirmation:** the name lights and a gold line
   traces from the Combat icon to Threat Meter's branch; the page header shows
   the Combat icon and name above the title; off empties the socket and mutes
   other off names, on sets the gem with a short drop-in. Then click Combat's
   first module, its last, and the first again, then a Utility module (with
   Settings > Appearance > Animations on): going to the last, the first
   module's gold branch pulls back and the gold runs on down the trunk from
   there (the line from the icon stays gold; nothing redraws from the top),
   then the last branch draws out; going back, the gold runs back up the
   trunk and leaves it faint below. The Utility click turns Combat's path
   faint and draws from the Utility icon.
3. **Navigation:** `/ptg` → sidebar → Buffs & Reminders. **Action:** click the
   plus twice, then click the group name twice. **Required state:** out of
   combat. **Confirmation:** the plus spins and folds only that group (branches
   pull back, then the list closes), then unfolds with branches drawing out; the
   name folds every other group, and clicking it again unfolds them all, with no
   flicker of other groups.
4. **Navigation:** `/ptg` → header → Search settings. **Action:** type
   `camera`, then press Enter. **Required state:** out of combat. **Confirmation:**
   a results list unfolds under the field over the page (the sidebar stays), with
   Camera distance under "Optimizations > Game"; Enter opens Optimizations and
   flashes Camera distance.
5. **Navigation:** `/ptg` → Home. **Action:** read each card, click a module
   chip, return with Home, click **Manage profiles**. **Required state:** out of
   combat, in a guild. **Confirmation:** What's new lines, chips per group with
   sockets, your guild's name, rank, online count and message of the day, the
   active profile, About with version and NoJumperMike; the chip opens its page
   and Manage profiles opens Settings at Profiles.
6. **Navigation:** `/ptg` → Utility → Cooldown Profits. **Action:** close the
   window, `/reload`, then `/ptg`. **Required state:** out of combat.
   **Confirmation:** the window reopens on Cooldown Profits.
7. **Navigation:** `/ptg` → Settings (gear) → Appearance. **Action:** switch
   **Animations** off, open a few pages and fold a group; switch it back on.
   **Required state:** out of combat. **Confirmation:** with it off, pages and
   folds change at once; with it on, the header leads the page in and folds
   animate.
8. **Navigation:** `/ptg` → Utility → Optimizations. **Action:** note your Fast
   loot, Hide red error text and Camera distance values; switch the page's
   header switch off, trigger a red error (for example, cast with no target),
   then switch it on. **Required state:** out of combat. **Confirmation:** the
   three values are the ones you had under Settings > Game; off shows red errors
   again (if Hide red error text was on) without changing the values; on hides
   them again.
9. **Navigation:** `/ptg` → header → **Edit Mode**. **Action:** click it on a
   module page with a display, then Done. **Required state:** out of combat.
   **Confirmation:** the editor opens on that module's display and its bar is
   titled Edit Mode; Done returns to the same page.
10. **Navigation:** `/ptg` → Utility → Optimizations → Chat shortcuts.
   **Action:** switch on **/rl reloads the interface** and **/kb opens Quick
   Keybind Mode**, close the window, type `/kb` in chat, press **Cancel**, then
   type `/rl`. Then switch both off and type `/rl` and `/kb` again. **Required
   state:** out of combat; no other addon using `/rl` or `/kb`.
   **Confirmation:** `/kb` shows Quick Keybind Mode with the action bar grids,
   as Settings > Keybindings > Quick Keybind Mode does; `/rl` reloads the
   interface; switched off, both give the game's unknown-command help.
11. **Navigation:** chat. **Action:** with **/kb opens Quick Keybind Mode** on,
   enter combat (attack a training dummy) and type `/kb`. **Required state:**
   in combat. **Confirmation:** Quick Keybind Mode does not open, one chat line
   says it is unavailable during combat, and no "blocked action" error appears.

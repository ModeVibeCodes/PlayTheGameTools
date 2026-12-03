# Quick Action Keyring (Quick Actions)

One on-screen button (the launcher) opens Class Training, Guild,
Cooldown Profits, your professions and your own actions in a ring around it.
A slot can hold a keyring of its own (a sub-ring). Only the launcher moves,
through the shared Edit Mode, where it is listed as **Quick Action Keyring**.
Its options are on its own page: `/ptg` -> sidebar **Quick Action Keyring** (on
by default; turning it off hides the launcher and ignores the keybind). Module
ID `quickActions`; files `Modules/QuickActions/Driver.lua` (launcher, look, layout,
motion, keybind), `Modules/QuickActions/Connectors.lua` (connector drawing),
`Modules/QuickActions/Rings.lua` (rings, sub-rings, custom actions, editing) and
`PlayTheGameTools_Options/Modules/QuickActions/Settings.lua` (the page and keyring editor).

Design history and the plan artifact: [QUICK_ACTIONS_REDESIGN.md](QUICK_ACTIONS_REDESIGN.md).

## Behavior

- **Look.** Every icon is a stack of discs: the border disc in the chosen
  color, a dark inline disc (Border "Solid With Dark Inline"), then the icon,
  masked round (or square). All sizes come from one pixel-snapped border width.
  The discs and the icon mask use the addon's own crisp 256 px
  `Media/Textures/QuickActions/Disc.tga`, and every layer is offset so the
  button's centre sits on the pixel grid (`QuickActions.PixelOffset`). Hover
  shows a soft glow and, with Icon Names "On Hover", the name below. The
  launcher always has a 1 px edge: neutral closed, gold with a glow open.
- **Defaults** are the owner's saved Obsidian design: steel 1 px borders, a
  segmented connector in obsidian, **no backdrop**, key ring launcher at 48 px,
  icons at 40 px, cascade motion at 320 ms. The **Style** preset row applies
  Obsidian, Steel Keyring, Gold Hairline (Revision 1), Slate Minimal, Arcane
  Segments or Storage Drawer at once; any other change reads as Custom.
- **Connector** (saved as `ringLine`): Segmented Track (arcs only in the gaps
  between icons), Split Ring (two wire turns that cross at the top), Chain
  Links, Spokes From the Launcher, Hanging Jump Rings, Orbit Track, Hairline,
  Hairline With Slot Ticks or None, in obsidian, steel, gunmetal, mint or
  gold. Drawn from `Line` regions plus `Media/Textures/QuickActions/Ring.tga`
  for jump rings; an open sub-ring gets the same connector.
- **Backdrop**: None (default), Soft Vignette or Dark Disc; the drawer shows a
  panel only with a backdrop.
- **Launcher art.** Key Ring uses `Interface\ContainerFrame\KeyRing-Bag-Icon`
  when `C_UIFileAsset.IsKnownFile` knows it, else `INV_Misc_Key_03`, else the
  gear.
- **Guild icon.** In a guild with a designed tabard, the Guild icon shows the
  guild's crest from `C_GuildInfo.GetGuildTabardInfo("player")`, refreshed on
  `PLAYER_GUILD_UPDATE`; otherwise the Guild Tabard icon.
- **Layout.** "Ring That Fans From Screen Edges" (default) places icons
  clockwise from the top and fans into an arc near screen edges; "Full Ring"
  extends the launcher's clamp instead; "Storage Drawer" lays rows of four
  beside the launcher toward the screen centre.
- **Keyrings.** `rings.main` lists the main ring's slots; the page's keyring
  editor arranges them. The Professions keyring fills itself with the learned
  professions that have a window (Profession & Food Bars on), minus any
  removed in the editor or hidden on that page, minus any placed elsewhere.
  Players add up to 8 keyrings of their own (12 slots each). Sub-rings live on
  the main ring only (one level deep). An empty keyring stays off the ring.
- **Sub-rings.** Sub-Rings Open "On Hover" opens a keyring after the pointer
  rests 0.3 s on its slot (a click also works) and closes it 0.5 s after the
  pointer has left both the slot and the sub-ring; "On Click" toggles on click.
  Sub-Ring Style "Fan Out" blooms the keyring outward from its slot while the
  main ring stays; "Replace" puts it in the main ring's place and the launcher
  shows a gold back arrow (click to go back). Escape backs out one level.
  Sub-Keyring Open: Fan Out From the Slot (default), Fade In or Off.
  Sub-Keyring Close: Collapse Into the Slot (default; icons draw back into the
  slot that opened them while fading), Fade Out (in place) or Off, over half
  the keyring speed. Closing the ring, opening another sub-ring or a rebuild
  ends a closing sub-ring at once.
- **Custom actions.** Drop a spell, item, macro, mount or toy on the editor's
  + slot (`GetCursorInfo`; the cursor is cleared when accepted). They become
  `InsecureActionButtonTemplate` buttons armed out of combat: `type=spell`,
  `item` (`item:<id>`), `toy`, `macro`, and a mount casts its spell (Forever has
  no mount type). An owned toy not in the bags is stored as a toy. Clicks do
  nothing in combat.
- **Addon buttons.** The + picker's **Addons** tab lists other addons'
  launchers: LibDataBroker-1.1 objects with an `OnClick` (what most minimap
  buttons are built from; read only when another addon loaded the library) and
  entries in Blizzard's Addon Compartment (`AddonCompartmentFrame
  .registeredAddons`, the minimap's addon list); a compartment entry with the
  same name as a launcher is the same addon and is listed once. A slot calls
  the launcher's `OnClick(button, mouseButton)` (or the compartment's
  `func(data, {buttonName})`): left-click opens it as its minimap button would
  and closes the ring; right-click passes through and leaves the ring open.
  Outside combat only. An addon that is not loaded stays off the ring and the
  editor says "Addon not loaded."; the ring rebuilds after
  `PLAYER_ENTERING_WORLD` so addons loading after this one are found. Errors
  inside the other addon go to the error handler (BugSack) without breaking
  the ring.
- **Closing.** The ring closes when the launcher is clicked again, after using
  an icon (Close After Using an Icon), on Escape (through `addon.Dialogs` as a
  layer), on a click anywhere else (`GLOBAL_MOUSE_DOWN` while open), when
  combat starts and when Edit Mode is entered.
- **Combat.** By default nothing opens in combat and the launcher is greyed.
  With Open During Combat on, the ring opens; Class Training, professions and
  custom actions are greyed with "Unavailable in combat"; Guild,
  Cooldown Profits and keyrings still work.
- **Keybind.** `PTGTOOLS_QUICK_ACTIONS` ("Open Quick Action Keyring") runs on
  key down and up (`runOnUp`). Keybind Opens "Toggle" or "While Held". A ring
  opened by the keybind binds 1-9 to its slots with `SetOverrideBindingClick`;
  a keyring's number opens it and rebinds 1-9 to its slots. Closing, or combat
  starting, clears them.
- **Open window marker.** A mint dot on the icon whose window is open (and on
  the launcher), a ring around it, or a glow on the launcher.
- **The page.** Keyring (editor, Sub-Rings Open, Sub-Ring Style); Keybind &
  Behavior (one Keybinding row with Set Keybinding and Clear, Keybind Opens and
  five switches); Look (Style, Connector, Connector Color); **Customize Look**
  (collapsed: Shape, Ring Icon Size, Launcher Size, Ring Spacing, Icon Names,
  Border, Border Color, Border Width, Icon Shape, Hover, Open Window Marker,
  Backdrop, Launcher Icon); **Animations** (Keyring Open and Close, Keyring
  Speed Fast/Normal/Relaxed, Sub-Keyring Open, Sub-Keyring Close); **Fine-Tune
  Animations** (collapsed: Duration, Stagger, Spin Amount). The keyring
  editor's row is as tall as the ring or the inspector's content, whichever
  is taller. The Keybinding field is 10 characters wide and centred. The page
  header's **Preview Keyring** opens or closes the ring. Search opens a
  collapsed section when a row in it is found.
- **The keyring editor.** Click a slot to select it; Earlier, Later, Remove,
  and Open for keyrings. Double-click a keyring to edit it; the centre button
  goes back. The + slot takes a dropped action or opens a list of built-in
  actions, keyrings not on the ring and New Keyring. A custom keyring has a
  name box (Enter saves). Removing a keyring that still has slots keeps it to
  add back later; an empty one is deleted.
- **Adding by category.** Click the editor's + slot: the inspector shows
  category tabs (Actions, Items, Mounts, Toys, Macros) and a list of what you
  have, seven at a time (Previous/Next or the mouse wheel for more). A click
  adds it to the keyring shown in the editor (the main keyring or one of your
  own) and the picker stays open for more. Actions: built-ins and keyrings not
  on the ring, and New Keyring (which then opens the new keyring on Items).
  Items: bags 0-4, items with a use effect (`C_Item.GetItemSpell`). Mounts:
  collected and not hidden for the character (`C_MountJournal.GetMountIDs`,
  `GetMountInfoByID`). Toys: the Toy Box's own filtered list, owned only (its
  filters are left alone). Macros: account and character (`GetNumMacros`).
  Each choice shows its icon; what is already on that keyring is left out; an
  empty category says why. The Professions keyring offers only its hidden
  professions.

## Saved settings

`modules.quickActions` in the profile, validated by `QuickActions.Initialize`
and `QuickActions.InitializeRings` (also run by profile validation; malformed
values are reported, never reset): `enabled`, `keyMode`, `numberKeys`,
`closeOnUse`, `closeEscape`, `closeOutside`, `openInCombat`, `shape`, `iconSize`
(28-60), `launcherSize` (30-60), `spacing` (12-44), `labels`, `border`,
`borderColor`, `borderWidth` (1-4, ring icons), `iconShape`, `glow`, `active`,
`backdrop`, `ringLine` (connector), `connectorColor`, `launcherIcon`,
`animation`, `duration` (100-400 ms), `stagger` (0-50 ms), `spin` (0-120),
`subRingOpen`, `subRingStyle`, `subRingOpenAnim` (`fan`, `fade`, `off`),
`subRingCloseAnim` (`collapse`, `fade`, `off`), and:

- `rings`: `main = {slots = {...}}`, `professions = {title, auto="professions",
  hidden = {[key]=true}}`, and `ring1`..`ring8 = {title, slots}`. A slot is
  `{kind="action", key}`, `{kind="ring", ring}` (main only), `{kind="spell",
  id}`, `{kind="item", id}`, `{kind="toy", id}`, `{kind="macro", name}`,
  `{kind="mount", id, spell}` or `{kind="addon", source, name}` (`source` is
  `ldb` with the data object name, or `menu` with the compartment title). Profile validation compares only this table's
  type against the default profile (`ProfileValidation.freeForm`).
- `knownActions`: built-in action keys already offered, so a built-in added in
  a later version joins the main ring once.
- `order` and `hidden` (revision 1): adopted once into `rings` (built-ins in
  that order without hidden ones, then the Professions keyring with hidden
  professions); both stay in the profile, validated and unread.

Existing profiles keep their saved look values; pick **Style -> Obsidian** to
take the new defaults. `iconSize` adopts, once, a changed Class Training or
Dungeon Loot `shortcutSize`; the Class Training key stays. Dungeon Loot was
removed (2026-11-29): its icon leaves every keyring and its saved table is
dropped after this adoption. The position is
`positions.quickActionsLauncher` (first seeded from the Class Training icon).

## Adding an icon

From the owning module, outside combat:

```lua
local button=addon.QuickActions:AddAction("myAction",{order=50,texture=path,
    color={r,g,b},title="Title",hint="Click to open.",combat=true,onClick=function() end})
addon.QuickActions:SetAvailable("myAction",true)
```

Add the key to `Q.BUILTINS` (it then joins the main ring once) and a `Q.KNOWN`
entry (so the editor names it while its module is off). Optional: `key`,
`texCoord`, `secure=true`. `UpdateAction`, `SetActionArt`, `SetActionOpacity`
and `SetActive` work as before. Owners never size icons.

## Native checks (pending owner confirmation)

New files (two Lua files, two textures) need one full client restart; later
edits need `/reload`. Existing profiles keep their look: first pick
`/ptg` -> sidebar **Quick Action Keyring** -> **Look** -> **Style** -> **Obsidian**.

1. **Navigation:** on-screen launcher. **Action:** click it, click again.
   **Required state:** out of combat, Class Training, Cooldown Profits and
   Profession & Food Bars on, Style Obsidian. **Confirmation:** icons cascade in
   with steel 1 px borders, dark short arcs between neighbouring icons and no
   dark disc behind them; a Professions slot shows your first profession's icon
   with a count; the second click sends them back.
2. **Navigation:** open ring -> rest the pointer on the Professions slot.
   **Action:** wait, move onto a profession icon, then away from both.
   **Required state:** Sub-Rings Open On Hover, Sub-Ring Style Fan Out.
   **Confirmation:** after a moment your professions fan out from the slot with
   their own short arcs; they stay while the pointer is on them; about half a
   second after leaving both they fold away. Clicking a profession opens its
   window and closes the ring.
3. **Navigation:** Quick Action Keyring page -> **Keyring**. **Action:** click
   +, click **New Keyring**, type `Travel` in the name box and press Enter,
   then drag your Hearthstone from the bags, a mount from the Collections Mounts
   tab and a spell from the spellbook onto the + slot; click the centre button.
   **Required state:** out of combat. **Confirmation:** each drop adds a slot
   with its icon; the main keyring now has a Travel slot showing the
   Hearthstone with a count of 3.
3a. **Navigation:** Quick Action Keyring page -> **Keyring**: double-click
   the Travel slot, click its **+** slot, then the **Mounts** tab.
   **Action:** click a mount; then the **Items**, **Toys** and **Macros** tabs
   and click one of each. **Required state:** out of combat.
   **Confirmation:** each list shows only what you have (collected mounts, owned
   toys, usable bag items, your macros) with icons; each click joins Travel,
   leaves its list and the note says what was added; long lists page with
   Previous/Next.
4. **Navigation:** open ring -> Travel slot -> Hearthstone. **Action:** click
   it; reopen and click the mount. **Required state:** out of combat, not
   mounted. **Confirmation:** the Hearthstone casts; the mount summons; the ring
   closes each time.
5. **Navigation:** page -> **Keyring** -> **Sub-Ring Style** -> **Replace**.
   **Action:** open the ring, click Travel, click the launcher, press Escape
   with Travel open. **Confirmation:** Travel takes the main ring's place and
   the launcher shows a gold back arrow; the launcher click (or Escape) returns
   to the main ring.
6. **Navigation:** page -> **Keybind & Behavior** -> **Set Keybinding**.
   **Action:** bind a key, press it, press the number shown on the Professions
   slot, then `1`. **Confirmation:** the ring opens with numbers; the
   Professions number fans it out and renumbers its slots; `1` opens the first
   profession; afterwards `1` is your action bar again.
7. **Navigation:** page -> **Keyring** editor. **Action:** select Cooldown Profits,
   click **Earlier**, **Remove**, then + -> **Cooldown Profits**; `/reload`.
   **Confirmation:** the ring follows the editor's order; the removed icon
   leaves the ring while Cooldown Profits stays on; + adds it back; the keyring
   survives the reload.
7a. **Navigation:** Quick Action Keyring page -> **Keyring**: double-click
   the Travel slot, click its **+** slot, then the **Addons** tab.
   **Action:** click **DungeonJournal**; open the ring, open Travel, left-click
   the DungeonJournal slot; reopen and right-click it; then disable
   DungeonJournal on the character select AddOns list and log in.
   **Required state:** out of combat; DungeonJournal enabled at first.
   **Confirmation:** the Addons tab lists your addons' minimap buttons
   (DungeonJournal once, with its book icon); left-click opens the journal and
   closes the ring; right-click does what the journal's minimap button's
   right-click does; with the addon disabled the slot leaves the ring and the
   editor shows it greyed with "Addon not loaded."
8. **Navigation:** page -> **Look** -> **Connector** and **Connector Color**.
   **Action:** try each connector and color with the page header's **Preview
   Keyring**. **Confirmation:** each draws as named; None shows no line;
   **Style** reads Custom after a change and Obsidian again when chosen.
8a. **Navigation:** page -> **Animations** -> **Sub-Keyring Close**.
   **Action:** with Collapse Into the Slot, open the ring, hover Professions,
   move away; repeat with Fade Out and Off; then try **Sub-Keyring Open** Fade
   In. **Confirmation:** the professions draw back into the Professions slot
   while fading; Fade Out fades them where they are; Off removes them at once;
   Fade In shows them appearing in place.
9. **Navigation:** page -> **Customize Look** (click Expand) -> **Backdrop**.
   **Action:** choose Soft Vignette, then None. **Confirmation:** a soft dark
   vignette appears behind the ring, then goes.
10. **Navigation:** open the ring, then ordinary combat. **Action:** click the
    launcher and press the keybind; then turn on **Open During Combat** and
    repeat. **Confirmation:** combat closes the ring at once and greys the
    launcher, with no blocked-action errors; with Open During Combat on the
    ring and keyrings open, and Class Training, professions and custom actions
    are grey with "Unavailable in combat".
11. **Navigation:** `/ptg` -> Edit Mode; drag the launcher to the left edge and
    a corner; Done. **Action:** open the ring and a sub-ring at each spot.
    **Confirmation:** the ring fans away from the edges; the button reaches the
    edge.
12. **Navigation:** `/ptg` -> Edit Mode; click the launcher; Style card
    **Settings**. **Confirmation:** settings open on the Quick Action Keyring
    page. Right-clicking the launcher outside Edit Mode does the same.
13. **Navigation:** Guild on, in a guild with a tabard. **Action:** open the
    ring. **Confirmation:** the Guild icon shows your guild's crest.
14. **Navigation:** sidebar **Quick Action Keyring** header switch. **Action:**
    turn it off, press the keybind, turn it on. **Confirmation:** the launcher
    disappears and the key does nothing; turning it on brings both back.

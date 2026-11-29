# Quick Action Keyring (Quick Actions)

One on-screen button (the launcher) opens Class Training, Dungeon Loot, Guild,
Cooldown Profits and your professions in a ring around it. Only the launcher
moves, through the shared Edit Mode, where it is listed as **Quick Action Keyring**.
Its options are on its own page: `/ptg` -> sidebar **Quick Action Keyring** (on by
default; turning it off hides the launcher and ignores the keybind).

Design history and the plan artifact: [QUICK_ACTIONS_REDESIGN.md](QUICK_ACTIONS_REDESIGN.md).

## Behavior

- **Look.** Every icon is a stack of discs: the border disc in the chosen
  color, a dark inline disc (Border "Solid With Dark Inline"), then the icon,
  masked round (or square). All sizes come from one pixel-snapped border width,
  so every edge matches. The discs and the icon mask use the addon's own crisp
  256 px `Media/Textures/QuickActions/Disc.tga` (the stock portrait mask's soft,
  low-resolution rim smeared a 1 px border), and every layer is offset so the
  button's centre sits on the pixel grid (`QuickActions.PixelOffset`): an odd
  pixel size centres mid-pixel, an even size on a pixel edge. Buttons realign
  after moving, a Style card change or a UI scale change. Hover shows a soft glow in the border color and,
  with Icon Names "On Hover", the name below. Interface icons are cropped to
  hide their baked-in bevel. The launcher always has a fine 1 px edge
  (Border Width sizes the ring icons): neutral when closed, gold with a glow
  when open.
- **Launcher art.** Key Ring uses `Interface\ContainerFrame\KeyRing-Bag-Icon`
  when `C_UIFileAsset.IsKnownFile` knows it, else `INV_Misc_Key_03`, else the
  gear. Dungeon Loot's icon is `Interface\Icons\INV_Misc_Dice_01`.
- **Guild icon.** In a guild with a designed tabard, the Guild icon shows the
  guild's crest: its background colour behind the emblem from
  `Interface\GuildFrame\GuildEmblemsLG_01`, read from
  `C_GuildInfo.GetGuildTabardInfo("player")` and refreshed on
  `PLAYER_GUILD_UPDATE` (the same data Forever's Guild micro button uses).
  Otherwise it shows the Guild Tabard icon `INV_Shirt_GuildTabard_01`.
- **Layout.** Shape "Ring That Fans From Screen Edges" (default) places icons
  clockwise from the top; near one screen edge they fan into a half circle
  facing away from it, near a corner into a narrower arc. "Full Ring" always
  makes a circle and extends the launcher's screen clamp so it opens on screen.
  "Storage Drawer" lays icons in rows of four on a panel beside the launcher,
  toward the screen centre. The radius grows with icon size and count.
- **Backdrop and ring line.** Soft Vignette (a feathered disc), Dark Disc (the
  old 62% disc) or None. The ring line is a hairline built from `Line`
  regions, optionally with a tick at each slot.
- **Motion.** Open and Close: Cascade (default), Spin Open, Bloom, Fade or Off,
  with Speed (100-400 ms), Stagger and Spin Amount. One `OnUpdate` moves each
  icon along a polar path and is removed when it finishes. Close takes 65% of
  the speed. Fade and Off close instantly, and combat, Edit Mode and Escape
  always close instantly.
- **Closing.** The ring closes when the launcher is clicked again, after using
  an icon (Close After Using an Icon), on Escape (Escape Closes the Ring,
  through `addon.Dialogs` as a layer), on a click anywhere else (Clicking
  Elsewhere Closes It, via `GLOBAL_MOUSE_DOWN` while open), when combat starts
  and when Edit Mode is entered.
- **Combat.** The ring and its icons are unprotected frames: Forever's
  `InsecureActionButtonTemplate` is not secure and only runs its click out of
  combat. By default nothing opens in combat and the launcher is greyed.
  With Open During Combat on, the ring opens; Class Training and the
  profession icons are greyed with "Unavailable in combat"; Dungeon Loot,
  Guild and Cooldown Profits still open their windows. Frames are created
  outside combat only.
- **Keybind.** `PTGTOOLS_QUICK_ACTIONS` ("Open Quick Action Keyring", WoW Key Bindings
  -> AddOns, or Set Keybinding on the page) runs on key down and up
  (`runOnUp`). Keybind Opens "Toggle": press opens, press again closes. "While
  Held": opens on press, closes on release. A ring opened by the keybind binds
  1-9 to its icons with `SetOverrideBindingClick` (Number Keys 1-9 Pick an
  Icon) and shows a number on each; closing, or combat starting, clears them.
  A mouse-opened ring never takes 1-9.
- **Open window marker.** While an icon's own window is open (training popout,
  Guild window, Cooldown Profits) the icon shows a mint dot and so does the
  launcher (Dot on the Icon), or a ring around the icon, or a glow on the
  launcher only.
- **Show, hide and order.** The Actions section lists every available icon and
  each module that is off ("Turn on Guild to use it."). Show hides an icon
  without turning its module off. Up and Down reorder; the order is saved by
  action key, and icons not in the saved order follow by their default order.
  Professions are keyed by profession (`profession:<skill line>`), not slot.
  A profession turned off on the Profession & Food Bars page also leaves the
  ring. With no icons left the launcher and its Edit Mode entry hide.
- **Right-click** the launcher (out of combat) opens the Quick Action Keyring page.
  Layout's Style card **Settings** opens it too.

## Saved settings

`modules.quickActions` in the profile, validated by `QuickActions.Initialize`
(also run by profile validation; malformed values are reported, never reset):
`enabled`, `order` (array of action keys), `hidden` (key -> true), `keyMode`,
`numberKeys`, `closeOnUse`, `closeEscape`, `closeOutside`, `openInCombat`,
`shape`, `iconSize` (28-60), `launcherSize` (30-60), `spacing` (12-44),
`labels`, `border` (`double` or `solid`; a saved `native` from the removed
experimental border reads as `double`), `borderColor`, `borderWidth` (1-4, ring
icons), `iconShape`, `glow`,
`active`, `backdrop`, `ringLine`, `launcherIcon`, `animation`, `duration`
(100-400 ms), `stagger` (0-50 ms), `spin` (0-120 degrees). Defaults are the
owner's saved design from the plan artifact.

`iconSize` adopts, once, a Class Training or Dungeon Loot `shortcutSize` the
player had changed from 40. Both `shortcutSize` keys stay in saved settings
and are still validated but no longer size anything. Dungeon Loot's
`shortcutOpacity` still applies to its icon.

The position is `positions.quickActionsLauncher`. Its first value comes from the
Class Training icon's saved position when present; Reset Shortcut Position returns
to the factory spot. `positions.dungeonLootShortcut`, both modules'
`shortcutPosition` and Dungeon Loot's `shortcutLocked` stay in saved settings, are
still validated and are no longer read for placement. The retired ring switches
(Class Training's and Dungeon Loot's `showShortcut`) stay in saved settings but
are no longer read or validated.

## Adding an icon

From the owning module, outside combat:

```lua
local button=addon.QuickActions:AddAction("myAction",{order=50,texture=path,
    color={r,g,b},title="Title",hint="Click to open.",combat=true,onClick=function() end})
addon.QuickActions:SetAvailable("myAction",true)
```

`combat=true` keeps the icon usable when Open During Combat is on. Add a
`Q.KNOWN` entry so the page lists the icon while its module is off. Optional:
`key` (stable settings key), `texCoord` (crop for non-icon art), `secure=true`
for an `InsecureActionButtonTemplate` icon whose owner sets the attributes.
`UpdateAction(id,{key=,title=})` renames or rekeys, `SetActionOpacity(id,a)`
fades an icon, and `SetActive(id,bool)` marks its open window. Owners never
size icons; the page's Ring Icon Size does.

## Native checks (pending owner confirmation)

New files (two Lua files, three textures) and the binding change need one full
client restart; later edits need `/reload`.

1. **Navigation:** on-screen Quick Actions launcher. **Action:** hover it,
   click it, click it again. **Required state:** Forever, out of combat, Class
   Training and Dungeon Loot on. **Confirmation:** a 48 px key ring button with
   a solid 1 px grey edge (not dots) and a tooltip "Quick Action Keyring / Click to open. /
   Right-click for settings."; clicking cascades the book and dice in from the
   centre over about a third of a second onto a thin gold ring over a soft dark
   vignette, the launcher edge turns gold with a glow; the second click sends
   them back to the centre and hides the ring. Every icon edge is solid, round
   and equally sharp at every position; the dice is centred.
2. **Navigation:** open ring -> hover each icon. **Action:** hover, move away.
   **Required state:** out of combat. **Confirmation:** a soft glow in the
   icon's border color and its name under it; both leave when the mouse leaves.
3. **Navigation:** `/ptg` -> sidebar **Quick Action Keyring** -> **Keybind &
   Behavior** -> **Set Keybinding**. **Action:** press a free key (for example
   `Q`), close settings, press it, press `1`, press the key twice more.
   **Required state:** out of combat, two or more icons. **Confirmation:** the
   field shows the key; the press opens the ring with a small number on each
   icon; `1` opens Class Training's popout and closes the ring; the next press
   opens it, the one after closes it; afterwards `1` is your action bar again.
   The key is also listed in WoW Key Bindings -> AddOns as "Open Quick Action Keyring".
4. **Navigation:** same page -> **Keybind Opens** -> **While Held**.
   **Action:** hold the key, release. **Required state:** out of combat.
   **Confirmation:** the ring stays open while held and closes on release.
5. **Navigation:** open ring. **Action:** press Escape; reopen and click empty
   world space; reopen and press Escape twice. **Required state:** Escape
   Closes the Ring and Clicking Elsewhere Closes It on. **Confirmation:**
   Escape closes the ring without opening the game menu; the world click
   closes it; with the ring closed, Escape opens the game menu as usual.
6. **Navigation:** Quick Action Keyring page -> **Actions**. **Action:** untick Show
   on Dungeon Loot, open the ring; tick it again; click Up on Dungeon Loot,
   open the ring; `/reload` and open the ring. **Required state:** out of
   combat. **Confirmation:** hiding removes the dice while Dungeon Loot stays
   on; after Up the dice is first (12 o'clock); the order survives the reload.
   Modules that are off are listed with "Turn on ... to use it." and no Show
   box.
7. **Navigation:** `/ptg` -> Edit Mode (header button); drag the launcher to
   the left screen edge, then a corner; Done. **Action:** open the ring at
   each spot. **Required state:** out of combat, Shape "Ring That Fans From
   Screen Edges". **Confirmation:** at the edge the icons fan into a half
   circle opening rightward; at the corner a narrower arc toward the screen
   centre; the button sits right at the edge (not pushed inward).
8. **Navigation:** Quick Action Keyring page -> **Layout** -> **Shape** -> **Storage
   Drawer**, then **Full Ring**. **Action:** open the ring after each.
   **Confirmation:** the drawer shows rows of up to four icons on a dark panel
   with a thin gold edge beside the launcher; Full Ring is a circle.
9. **Navigation:** open ring -> Class Training book. **Action:** click it, look
   at the launcher, open the ring, close the popout with Minimize.
   **Required state:** out of combat. **Confirmation:** a mint dot sits on the
   launcher and on the book icon while the popout is open; both go when it
   closes.
10. **Navigation:** open the ring, then enter ordinary combat. **Action:** click
    the launcher and press the keybind in combat; leave combat; then turn on
    **Open During Combat** and repeat. **Required state:** safe ordinary
    combat. **Confirmation:** combat closes the ring at once and greys the
    launcher; nothing opens and there are no blocked-action errors. With Open
    During Combat on, the ring opens; the book and professions are grey with
    "Unavailable in combat"; the dice still opens Dungeon Loot.
11. **Navigation:** Quick Action Keyring page -> **Appearance** and **Animation**.
    **Action:** try each Border, Border Color, Icon Shape, Hover, Backdrop,
    Ring Line, Launcher Icon and Open and Close choice, using **Open the
    Ring** to preview. **Confirmation:** each choice changes the ring at once;
    Border offers Solid With Dark Inline and Solid; Border Width changes the
    ring icons while the launcher keeps its 1 px edge; Key Ring shows a key
    ring (or a key if the client lacks that art).
12. **Navigation:** `/ptg` -> Edit Mode; click the launcher; Style card
    **Settings**. **Action:** click it. **Confirmation:** settings open on the
    Quick Action Keyring page. Right-clicking the launcher outside Edit Mode does the
    same.
13. **Navigation:** `/ptg` -> **Quality of Life** -> **Profession & Food Bars**
    (header switch on), then the ring. **Action:** click each profession icon;
    hide one on the Quick Action Keyring page. **Required state:** out of combat, at
    least one learned profession. **Confirmation:** each click opens that
    profession's window and closes the ring; the hidden one leaves the ring but
    stays on the profession bar.
14. **Navigation:** sidebar **Quick Action Keyring** header switch. **Action:** turn
    it off, press the keybind, turn it on. **Confirmation:** the launcher
    disappears and the key does nothing; turning it on brings both back.

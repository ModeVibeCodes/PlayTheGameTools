# Trinket Swap

Opt-in module (`trinketSwap`, Quality of Life). A small bar that stays on
screen with your two trinket slots: click one to use the trinket worn there,
point at it to swap in another trinket from your bags. Designed in the PTG v2
design artifact (Exploring: Trinket Swap); the user chose one menu per slot,
opening on hover, no auto swap, no key bindings, and Carrot on a Stick listed
like any other trinket while Buff Reminders keeps its own carrot reminder.

## What it does

- **Bar** (`PlayTheGameToolsTrinketSwapFrame`, Layout element `trinketSwap`):
  Trinket 1 and Trinket 2, each with the worn trinket's own icon, its slot
  number, the cooldown swipe and the time left (3:12 from a minute up, whole
  seconds below). The 30-second wait after equipping a trinket shows the same
  way. An empty slot shows the character sheet's empty trinket slot art,
  greyed. Cooldowns of 1.5 s or less (the global cooldown) are not shown.
- **Look** (user choice, 2026-11-29, from the style options canvas): no panel
  and no outline behind the bar, 6 px between the icons. In the **Blizzard**
  theme each icon wears Forever's own action-button frame and is rounded off
  by its mask, and the swap menu sits on the tooltip backdrop. In the
  **Modern** and **mode** themes the icons stand bare with a thin black edge
  and a soft shadow, the swap menu too. If the client lacks the frame art,
  the Blizzard theme falls back to the bare look. Themes apply after a reload.
- **Click to use**: a left-click uses whatever is worn in that slot, in combat
  too. Nothing happens for an empty slot.
- **Swap menu**: pointing at a slot opens that slot's menu: just the icons of
  the other trinkets in your carried bags (never the bank), in bag order, each
  with its own cooldown swipe. No names or text; each icon's tooltip has the
  item. Worn trinkets and non-trinkets are left out; with **Only trinkets with
  a Use effect**, passive ones too. Click an icon to put that trinket in the
  slot. Up and down stack the icons in a column over the slot, left and right
  in a row beside the bar, the first icon nearest the bar; past six they wrap
  into another column or row. The menu opens from the bar's outer edge in the
  **Menu opens** direction and flips when there is no room, so it never covers
  the bar. It closes once the mouse has been over neither the bar nor the menu
  for 0.3 s. With no other trinket to offer, no menu opens and the slot's
  tooltip says so.
- **In combat**: the game does not change trinkets in combat. A pick waits on
  the slot as a small gold-edged icon in its corner, and its icon in the menu
  gets a gold edge. When combat ends Trinket 1's pick goes on, then
  Trinket 2's half a second later (so the first swap's items are no longer
  locked). Picking the same trinket for the other slot moves the wait there.
  **Right-click** a slot to cancel its waiting swap. With **Swap after combat**
  off the menu stays closed in combat.
- **Tooltips**: the worn trinket's game tooltip on a slot (opposite the menu).
  Pointing at a menu icon behaves like the character sheet's own swap flyout:
  the item button highlight, the bag item's tooltip right of the icon on the
  left half of the screen and left of it on the right half, the comparison
  with what you wear, kept up to date while you point at it. The only added
  line is a gold one for a pick waiting for combat to end. **Tooltips** off
  hides both.
- **Hide out of combat**: the bar fades out (alpha 0) out of combat and shows
  in combat. It is faded rather than hidden so its slots keep their screen
  rectangles for the click buttons; a secure state driver shows the click layer
  only in combat, so nothing invisible is clickable out of combat.
- **Layout**: always shows the bar and removes the click buttons so it can be
  dragged. The Style card's Scale, Opacity, Text size (slot numbers and times)
  and Background apply. Background is the icons' backing: the action-button
  frame (Blizzard theme) or the soft shadow (other themes). Off leaves each
  icon with its thin black edge alone; the swap menu is unaffected.

Not included (user decision): automatic swapping and key bindings.

## How it works (APIs)

All checked in Blizzard's published Forever source (Gethe/wow-ui-source,
`forever` branch) before use.

- **Icon frame** (Blizzard theme): the atlases `UI-HUD-ActionBar-IconFrame`
  (46x45 over a 45x45 icon, anchored top left), `UI-HUD-ActionBar-IconFrame-Mask`
  and `UI-HUD-ActionBar-IconFrame-Mouseover` (the menu icons' highlight), as
  `Blizzard_ActionBar/Mainline/ActionButtonTemplate.xml` uses them; the
  Forever `Blizzard_ActionBar.toc` loads that `[Family]` template for the
  Camelot game type. Each atlas is checked with `C_Texture.GetAtlasInfo`
  first; the mask is a `CreateMaskTexture` added with `AddMaskTexture`.
- **Click layer** (`Modules/TrinketSwap/Display.lua`): two
  `SecureActionButtonTemplate` buttons on a separate layer on UIParent, laid
  over the slot icons out of combat (the Position Manager refuses protected
  frames, as in Buff Reminders). Each button has `type1="item"` and
  `item1="13"` or `"14"`. `SecureTemplates.lua` passes the item attribute to
  `SecureCmdItemParse` (`Blizzard_ChatFrameBase/Shared/ChatFrameUtil.lua`),
  which reads a bare number as an inventory slot, takes
  `GetInventoryItemLink("player", slot)`, and `SecureCmdUseItem` then calls
  `UseInventoryItem(slot)`. So a swap never needs a rebind. An empty slot has
  no `type1` (SecureCmdItemParse would hand the action a nil item). In combat
  nothing in that layer is shown, hidden, moved or rebound; equipment, screen
  size (`DISPLAY_SIZE_CHANGED`), position and style changes wait for
  `PLAYER_REGEN_ENABLED`.
- **Worn trinkets**: `GetInventoryItemID`, `GetInventoryItemTexture`,
  `GetInventoryItemCooldown` (start, duration, enable) and
  `GameTooltip:SetInventoryItem`, as the Camelot character sheet
  (`Blizzard_UIPanels_Game/Camelot/PaperDollFrame.lua`) uses them. Empty slot
  art: `C_PaperDollInfo.GetInventorySlotInfo("Trinket0Slot"/"Trinket1Slot")`
  (slot names from `CharacterTrinket0Slot`/`CharacterTrinket1Slot`).
- **Bag trinkets**: `C_Container.GetContainerNumSlots`,
  `C_Container.GetContainerItemInfo` (itemID, iconFileID, quality,
  hyperlink, itemName), `C_Container.GetContainerItemCooldown`, bags 0 to
  `Constants.InventoryConstants.NumBagSlots` (as Buff Reminders reads them);
  `C_Item.GetItemInfoInstant` (equip slot `INVTYPE_TRINKET`),
  `C_Item.GetItemSpell` and `C_Spell.GetSpellDescription` (the Use line),
  `C_Item.GetItemIconByID`, `C_Item.GetItemNameByID`,
  `GameTooltip:SetBagItem`. Menu icon hover follows
  `EquipmentFlyoutButton_UpdateTooltip` (`Blizzard_FrameXML/EquipmentFlyout.lua`):
  `SetOwner(icon, "ANCHOR_NONE")`, `SetAnchorType` from `GetRight()` against
  `GetScreenWidth()/2`, `SetBagItem`, `GameTooltip_ShowCompareItem`
  (`Blizzard_GameTooltip/Mainline/GameTooltip.lua`, the one Forever loads), an
  `UpdateTooltip` on the icon that `GameTooltip_OnUpdate` calls again, and
  `ResetCursor` on leave; highlight `Interface\Buttons\ButtonHilight-Square`
  (ADD), as `Blizzard_ItemButton/Shared/ItemButtonTemplate.xml`. Names still loading after
  login are requested with `C_Item.RequestLoadItemDataByID` and read again on
  `ITEM_DATA_LOAD_RESULT`.
- **Swapping**: from the menu row's own (plain) click, out of combat only,
  the way the character sheet's swap flyout does it
  (`PaperDollFrameItemFlyoutButton_OnClick` → `EquipmentManager_RunAction` →
  `EquipmentManager_EquipContainerItem`, `Blizzard_FrameXML/Mainline/EquipmentManager.lua`,
  which Forever loads): `ClearCursor`, `C_Container.PickupContainerItem(bag, slot)`,
  `CursorHasItem`, `C_PaperDollInfo.CursorCanGoInSlot(invSlot)`,
  `IsInventoryItemLocked(invSlot)`, then `PickupInventoryItem(invSlot)`. The
  client plays the trinket's own pick-up and put-down sounds for that, as for
  a swap on the character sheet; the worn trinket goes to the bag slot the
  new one came from. The bag slot is the menu row's if it still holds the
  trinket, else wherever it is now in your carried bags. When it can't go in
  or the slot is still locked by the last swap, the cursor is cleared and the
  swap refused. If those calls are missing or the item doesn't come up on the
  cursor, `C_Item.EquipItemByName(hyperlink or itemID, slot)` (silent) does it
  instead, as the Buff Reminders carrot reminder does (Blizzard's
  `/equipslot` makes the same call,
  `Blizzard_ChatFrameBase/Shared/SlashCommands.lua`). If a swap fails at
  once, chat says which trinket could not go in and why, and the menu stays
  open. A refill of the open menu (bag and cooldown events) never hides or
  moves an icon that stays, since hiding the one under the mouse between press
  and release cancels its click. A queued pick is put on only if
  `C_Item.GetItemCount` still finds it.
- **Updates**: `PLAYER_EQUIPMENT_CHANGED`, `BAG_UPDATE_COOLDOWN`,
  `BAG_UPDATE_DELAYED`, `PLAYER_ENTERING_WORLD`, `PLAYER_REGEN_DISABLED`,
  `PLAYER_REGEN_ENABLED`, `ITEM_DATA_LOAD_RESULT`, `DISPLAY_SIZE_CHANGED`. The
  time text ticks every 0.2 s only while a shown slot is cooling down.

## Saved data

Settings in the profile (`modules.trinketSwap`), validated by
`M.Initialize` from `ProfileValidation:Normalize`: `showTime`, `tooltips`,
`hideOutOfCombat`, `menuDirection` (`up`/`down`/`left`/`right`), `useOnly`,
`queue` (Swap after combat), and `x`/`y`, which only mirror the Layout
position as other displays' legacy keys do. The position and style are
Layout's (`positions.trinketSwap`). Waiting swaps are session-only and are
dropped when the module is turned off. Nothing existing is changed.

## Limitations

- Two copies of the same trinket show once; the first in bag order goes on.
- A swap the client refuses (for example while casting) is not retried; the
  bar shows what is actually worn.
- A pick made in combat whose item left your bags before combat ended is
  dropped.

## Manual checks (native confirmation pending)

New files: restart the client once after updating.

| Check | Navigation | Action | Required state | Confirmation |
| --- | --- | --- | --- | --- |
| T1 Turn on | `/ptg` → sidebar **Trinket Swap** | Turn on the page header switch | Out of combat | A small bar appears below and left of the screen centre with your two trinkets' own icons, numbered 1 and 2 |
| T2 Use | The bar | Left-click a slot whose trinket has a Use effect | Trinket off cooldown | The effect fires; the slot shows the cooldown swipe and time left counting down |
| T3 Use in combat | The bar | Enter combat, then left-click the other slot | A Use trinket worn there | It is used in combat; no error |
| T4 Swap | The bar | Point at Trinket 1, point at an icon in the menu, then click it | Out of combat; another trinket in your bags | A column of your bag trinkets' icons opens above Trinket 1. The icon you point at lights up and shows its item tooltip beside it with the comparison to your worn trinkets. The one you click goes into Trinket 1 with the same pick-up and put-down sounds as dragging it from your bags onto the character sheet's trinket slot, and the slot shows a 30-second wait |
| T5 Swap in combat | The bar | In combat, point at Trinket 2 and click an icon; then leave combat | **Swap after combat** on | The pick shows as a small gold-edged icon in the slot's corner and gets a gold edge in the menu; when combat ends it goes into Trinket 2 |
| T6 Cancel | The bar | In combat, pick a trinket for a slot, then right-click that slot | As T5 | The corner icon goes away; nothing is swapped after combat |
| T7 Use effect filter | Sidebar **Trinket Swap** → **Swap menu** | Tick **Only trinkets with a Use effect**, then point at a slot | A passive trinket in your bags | The passive trinket is no longer in the menu |
| T8 Menu opens | Sidebar **Trinket Swap** → **Swap menu** → **Menu opens** | Pick **Down**, then point at a slot; then pick **Right** and point again | Bar not at the bottom or right edge | **Down**: a column of icons below the bar. **Right**: a row of icons to the right of the bar |
| T9 Hide out of combat | Sidebar **Trinket Swap** → **Bar** | Tick **Hide out of combat**; enter combat; click a slot | Out of combat at first | The bar disappears; it appears in combat and a click there uses the trinket |
| T10 Layout | Sidebar **Trinket Swap** → **Position and style** | Click **Edit in Layout**; drag the bar; change Scale on the Style card; click **Done** | Out of combat | The bar moves and resizes; after Done, clicking and pointing at the slots still work at the new place and size |
| T11 Carrot | Buff Reminders on | Mount with Carrot on a Stick in your bags | Out of combat | Buff Reminders still offers **Equip**; Trinket Swap's menu lists the carrot like any trinket |
| T12 Look, Blizzard | `/ptg` → Settings → Appearance → Theme | Pick **Blizzard**, click **Reload now**, then point at Trinket 1 | Trinket Swap on; another trinket in your bags | No dark panel behind the bar. Each trinket icon has the same frame and rounded corners as your action bar buttons; the swap menu has the tooltip border and its icons have that frame too |
| T13 Look, Modern | `/ptg` → Settings → Appearance → Theme | Pick **Modern**, click **Reload now**, then point at Trinket 1 | As T12 | No panel and no frame: each icon has a thin black edge and a soft shadow, and the swap menu is just the icons with no backing |
| T14 Background | Sidebar **Trinket Swap** → **Position and style** | Click **Edit in Layout**, turn **Background** off on the Style card, then on | Out of combat | Off: the frames (Blizzard) or shadows (Modern) go away, leaving thin black edges. On: they come back |

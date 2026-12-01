# Buff Reminders

Module `buffReminders`, title **Buff Reminders** (Quality of Life), off by
default. It warns when your class buffs, poisons, imbues, totems, group buffs
or food are missing or about to run out, and can reapply them with a click.
With none of a reminder's item carried, the click can make one (poisons, weapon
oils, sharpening stones, Warlock stones); see [Making one](#making-one).
Every class sees only its own buffs plus the general ones (food, elixirs,
weapon oils and stones).

Status: mock-tested (`tests/buff_reminders.py`, `tests/buff_reminders_custom.py`
plus the full suite). Players can also build their own bars; see
[Custom bars](#custom-bars). Native
behaviour, secure casting and the Forever-only IDs below need in-game checks.
New TOC files: restart the client once after updating, then `/reload` out of
combat works for later changes.

## What it reminds about

| Class | Reminders (default on unless marked opt-in) | Detected by |
| --- | --- | --- |
| All | Food buff (any Well Fed or Forever food aura); Elixirs and flasks (opt-in); Weapon oils and stones (opt-in); Carrot on a Stick (only if you own one) | Aura; weapon enchant (Temporary); trinket slots and mounted state |
| Warrior | Battle Shout | Aura |
| Paladin | Blessing (yours, on you); Paladin aura; Righteous Fury (opt-in) | Aura, "one active" check |
| Hunter | Aspect; Trueshot Aura; Pet | "One active" check, aura, pet unit |
| Rogue | Main-hand poison; Off-hand poison | Weapon enchant (Imbue) |
| Priest | Power Word: Fortitude; Inner Fire (warns at 5 charges); Divine Spirit, Shadow Protection, Shadowform (opt-in) | Aura |
| Shaman | Main-hand and Off-hand imbue; Elemental shield (warns at 1 charge); one totem per element you pick (Air defaults to Windfury Totem) | Weapon enchant (Imbue), aura, totem slot |
| Mage | Arcane Intellect; Armor; Dampen or Amplify Magic (opt-in) | Aura |
| Warlock | Demon Armor (or Skin); Demon; Soulstone (in a group only, unless **Soulstone when solo** is on); Firestone or Spellstone (opt-in) | Aura, pet unit, group aura, weapon enchant |
| Druid | Mark of the Wild; Thorns (opt-in, on whoever you cast it) | Aura, group aura |

A reminder appears only once its spell is learned (the highest known rank is
cast). Group versions count: Prayer of Fortitude satisfies Fortitude, Arcane
Brilliance satisfies Arcane Intellect, Gift of the Wild satisfies Mark, Greater
Blessings satisfy blessings.

**Group watcher** (Paladin blessings, Fortitude, Divine Spirit, Arcane
Intellect, Mark of the Wild): one small icon per group member with the
player's name in class colour, your buff's timer, red when missing, crossed out
when dead. Paladins see which blessing each player has from them (Might for
Warriors, Rogues and Hunters, Kings for Paladins, Wisdom for others, until a
read shows what you actually gave). In raids the icons shrink and group by
class so 20 players fit in one strip; layouts for groups over five players are
due for refinement.

## How timing works

Forever marks aura data `SecretWhenUnitAuraRestricted` (combat, encounters,
PvP; `Blizzard_APIDocumentationGenerated/UnitAuraDocumentation.lua` in the
`forever` branch of Gethe/wow-ui-source, build 1.60.1.71139). So:

1. **Out of combat**, a complete read of your auras and your group's records
   each buff's end time, charges and caster. Only a complete read proves a buff
   is gone (`M:ReadAuras`).
2. **In combat**, timers count down from those end times. They show the
   number only, like out of combat; the tooltip says "Counted from the last
   read before combat." Still read live: deaths (`UnitIsDeadOrGhost`, clears that
   player's buffs; a Soulstone outlives death), your own casts
   (`UNIT_SPELLCAST_SUCCEEDED`, plus the target from `UNIT_SPELLCAST_SENT` for
   group buffs), totem slots (`PLAYER_TOTEM_UPDATE` / `GetTotemInfo` unless the
   slot is secret), weapon enchants (`C_Item.GetWeaponEnchantInfo`) and
   resources.
3. **After combat**, a full read replaces every estimate. Things the estimate
   cannot see (an enemy dispel, another player overwriting your buff) show up
   here.

Warning time: 25% of the buff's duration, at most 5 minutes (Battle Shout warns
at 45 s), or the fixed time chosen in **Warn before expiry**. Poisons use the
adopted Poison Reminder time and charge warnings.

## Resources

When you can't apply a reminder it is dimmed (default) or hidden (**Can't apply
it**). Out of mana or rage always dims, never hides, since it passes. Spells use
`C_Spell.IsSpellUsable` (`insufficientPower`); items use `C_Item.GetItemCount`
(poisons, oils, stones, food, Soulstones, Soul Shards). Soulstone shows
**Create Soulstone** with only a shard, and dims or hides with neither. A
poison, oil or stone reminder with none carried that can be made now (see
[Making one](#making-one)) is not dimmed or hidden.

## Click to reapply

`Modules/BuffRemindersSecure.lua`: a separate layer of
`SecureActionButtonTemplate` buttons on UIParent, laid over the visual icons out
of combat. The displays stay plain frames (Position Manager refuses protected
frames). Left-click casts: self buffs on you; poisons, oils and stones on the
right weapon slot (`target-slot`); totem icons cast the chosen totem;
**Totems Missing** runs a `/castsequence` of the missing ones; Soulstone and
Thorns use `[@target,help,nodead][@player]` (your friendly target, else you);
watcher icons cast on that player's unit. Right-click only dismisses (until the
next loading screen). In combat nothing in this layer is shown, hidden, moved
or rebound: icons keep their combat-start places (a buff reapplied mid-fight
stays as a faded icon; one right-clicked mid-fight hides and leaves its place
empty, though its button there still reapplies on left-click until combat
ends), and a reminder that first appears mid-fight is visual
only until combat ends. Displays hold their size in combat, and "Most urgent only"
does not re-sort, so icons stay under their buttons. With **When Needed (OOC)** or
**Always Outside Combat** a secure state driver hides the whole click layer in
combat. Watcher buttons target unit tokens (party1, raid5): if the roster is
reordered mid-fight a button may point at a different player until combat
ends. Elixirs have no click.

## Making one

`Modules/BuffRemindersCraft.lua`. Setting: **Reminder** group → **Left-click
makes one** (on by default). Finished items always come first: the click only
makes one when the reminder's own item (the hand's poison family, the stone you
use, your last oil) is not in your bags. One per click; the next click applies
it to the weapon. Out of combat only.

- **Warlock Firestone / Spellstone**: no stone carried, a Soul Shard and the
  spell known: the click casts the highest known **Create Firestone** /
  **Create Spellstone** rank through the secure click layer (Create Firestone
  6366, 17951, 17952, 17953; Create Spellstone 2362, 17727, 17728; one Soul
  Shard each, no other reagent). Soulstone already worked this way and is
  unchanged (it ignores the setting).
- **Poisons, weapon oils, sharpening stones** are profession recipes. Forever
  has no Classic tradeskill API (`DoTradeSkill` and friends are absent from
  Blizzard's Forever source); professions use `C_TradeSkillUI` and the unified
  Professions window, where Poisons is its own profession (skill line 40;
  Enchanting 333, Blacksmithing 164). The click layer's button has no secure
  action for these; its `PostClick` (inside the click, which
  `C_TradeSkillUI.OpenTradeSkill` needs) opens the profession, waits until
  `GetBaseProfessionInfo().professionID` matches and `IsTradeSkillReady()` (as
  Blizzard's profession page does, up to 3 s), then calls
  `C_TradeSkillUI.CraftRecipe(recipe, 1)`. The window is closed with
  `CloseTradeSkill()` once the cast ends (`UNIT_SPELLCAST_SUCCEEDED`, failed,
  interrupted, `UPDATE_TRADESKILL_CAST_STOPPED` or
  `TRADE_SKILL_ITEM_CRAFTED_RESULT`), only if no profession window was open
  before the click. Combat starting before the craft begins drops it.
- **Which rank**: the highest learned rank of the pick that your bag reagents
  can make. Reagents come from `C_TradeSkillUI.GetRecipeSchematic(recipe, false)`
  (basic required slots; Blizzard reads schematics with the window closed for
  tracked recipes), not from bundled data, since Forever's reagents differ
  from Classic. Learned: `GetRecipeInfo(recipe).learned` or `IsPlayerSpell`; if
  neither says so with the window closed, the recipes seen the last time that
  profession's window was open (`TRADE_SKILL_LIST_UPDATE`) and
  `NEW_RECIPE_LEARNED` are remembered per character outside profiles in
  `PTGToolsDB.buffReminderRecipes.characters[characterKey][recipeID]` (only
  `true` entries are read; an open window that says a recipe isn't learned
  clears that one entry). A "not learned" answer is
  asked again after 10 s, since recipe data can arrive after login.
- **Recipe → item** (Wowhead Forever): Instant Poison I–VI 8681, 8687, 8691,
  11341, 11342, 11343; Deadly Poison I–V 2835, 2837, 11357, 11358, 25347;
  Crippling 3420, 3421; Mind-numbing 5763, 8694, 11400; Wound 13220, 13228,
  13229, 13230; Wizard/Mana oils 25124–25130; sharpening stones 2660, 2665,
  2674, 9918, 16641, Elemental 22757; weightstones 3115, 3116, 3117, 9921,
  16640 (`D.recipes`, `D.itemRecipes`).
- **Menus**: a **Make one** group lists what you have none of but can make now,
  with how many your reagents allow; picking a row makes one and becomes the
  reminder's default. When the click's own pick can't be made but something
  else can, the click opens the menu.
- **Fallback**: if the craft doesn't start within 1.5 s (or `CraftRecipe`
  errors), the window stays open on the recipe (`OpenRecipe`) and a chat line
  says to press **Create**. If the profession can't be opened, a chat line
  says so.
- **Tooltip**: "You have none: left-click to make <item>, then click again to
  apply it."

## Choice menus and last used

`Modules/BuffRemindersMenu.lua`. Every reminder with a choice (poison per hand,
food, Shaman imbue per hand, weapon oil, Firestone/Spellstone, blessing,
Paladin aura, aspect, Mage armor, demon, totem per element):

- **Click** applies what you used last for that icon: the poison family last put
  on that hand (best rank carried), the food picked in its menu (see **Food
  icon eats**), the last oil.
- **Corner tab**: a plain button at the icon's bottom-right, above the click
  layer. It opens a menu of everything you could apply. Picking a row casts or
  uses it through a secure button and makes it the new default.
- **Look**: under the **Blizzard** interface theme (the default) both use stock
  client art: the tab is the round chat scroll button (`UI-ChatIcon-Scroll*`),
  sized to half the icon (16-22 px), pointing where the menu opens (rotated for
  left/right), pressed while open, with the stock mouse-over glow. The menu has
  the stock tooltip backdrop (`W.BlizzardBackdrop`), gold group titles as
  written, the stock dropdown check (`UI-DropDownRadioChecks`) beside the last
  used, stack counts on the icons as in a bag slot, out-of-stock rows in grey,
  the quest-log row highlight, and each item's or spell's own game tooltip on
  hover. Other themes keep the flat menu, small capitals and the gold corner
  fold. The look is chosen when the menu is made; a theme change needs a reload
  anyway.
- **Nothing used yet, or none left**: the click opens the menu instead, with a
  note saying why.
- **Placement**: the menu starts from the display's outer edge (never the icon)
  in the direction set by **Menus open**, flipping when there's no room, so it
  never covers a reminder.
- **Memory**: item picks (poisons, food, oils, stones, imbues per hand) are saved
  per character in `lastUsed[characterGUID]`, so they survive `/reload`, loading
  screens and logouts. Spell picks are the saved choices. Eating food or
  applying a poison yourself also updates it (best effort: a food whose count
  dropped right after you started eating, or a poison whose count dropped as a
  hand gained a new poison).
- **Food icon eats** (General section, shown while the Food buff reminder is
  on): **Food picked in its menu** (default) or **Last food eaten**. Food keeps
  two values per character: `lastUsed[guid].foodPick` (the menu pick) and
  `lastUsed[guid].food` (the last food eaten, learned from your bags). With the
  default, eating other food (bread to heal, conjured food) never replaces the
  pick; before any menu pick (including saves from older versions) the last
  food eaten is used. **Last food eaten** is the earlier behaviour.
- **Food groups**: Well Fed foods first, from the item tooltip ("Well Fed" or
  "experience"); when the tooltip can't be read, all food is one list.
- **Which bag items are food**: Food & Drink items (class 0, subclass 5) whose
  use spell is a known food spell (by ID or name) or whose tooltip says "eating";
  drinks ("drinking") stay out. Forever's Well Fed foods use **Nutritious Food**
  (1249515, 1249522 on Wowhead's Forever database, one ID per stat), matched by
  ID and by its name, not the Classic "Food" spells. Right after login item
  details can still be loading: the addon asks for them once per item and reads
  the bags again on `ITEM_DATA_LOAD_RESULT`, so the food icon stops being dimmed
  without a bag change. An item's use text is spell text that can arrive after
  the item itself (no event): a tooltip read that says neither "eating" nor
  "drinking" is not kept, and that bag is read again 2 seconds later, up to 5
  times per item. An item still saying neither after 5 readable looks counts as
  not food until the next `/reload`.
- **Bag reads**: out of combat, on every bag change. `BAG_UPDATE` only notes
  which carried bag changed; `BAG_UPDATE_DELAYED` (once per burst) re-reads just
  those bags and reuses the last read of the others. Each item's kind (food or
  not) is worked out once and kept, so a re-read is one container call per slot.
  A loading screen or combat end reads every bag; so does a `BAG_UPDATE_DELAYED`
  with no `BAG_UPDATE` before it. Changes during combat wait for combat to end.
- **Combat**: the menu is a `SecureHandlerStateTemplate` frame that a
  `[combat]` state driver hides the moment combat starts; tabs hide too, and no
  menu opens until combat ends. Escape closes it out of combat.
- Not in text mode (no tabs there; a click with nothing to apply still opens
  the menu).

## Settings and Layout

Settings page (one scroll): **Reminder** (Show reminder, Time reminder, Charge
reminder, Show charges, Left-click reapplies, Right-click dismisses, Left-click
makes one, When, Warn before expiry, Display, Can't apply it), **[Class] Buffs**
(chips and what to cast: blessing, aura, aspect, imbue, shield, armor, demon,
poisons, stone; Warlock **Soulstone when solo**;
Rogue poison time warning (1–20 min) and charge warning (5–25 charges); Shaman totem per element and **Several
totems missing**), **Group** (watch my buffs, icons or list), **General**,
**Where to Show** (Open World, Dungeons, Raids, Battlegrounds, While resting,
hide while mounted or flying, hide while dead) and **Look** (Customize Display,
Customize Group Watcher, Restore Dismissed).

Layout: two displays, **Buff Reminders** and **Buff Reminders: Group**. Both
start with no background (`element.backgroundDefault=false`; other displays keep
theirs). Besides the shared Scale, Opacity, Text size and Background, each Style
card has its own groups (an approved exception to the v2 rule, kept off settings
pages); only the first group starts open:

- **Display**: Grow, Spacing, Menus open (Up, Down, Left, Right), Glow, Sound.
- **Icons**: Width, Height, Border size (default 1 px, drawn inside the icon),
  Missing, Expiring and Fine colour swatches (game colour picker), Fine border.
- **Timer text**: Font (game, chat and every SharedMedia font), Size, Outline
  (None, Outline, Thick), Position (below, above, inside bottom, centre or top,
  hidden), Colour (by state or white). Text mode uses the same font.
- **Hand labels** (poisons, imbues, oils, stones): Show, Text (MH / OH or Main
  Hand / Off Hand, also used in text mode), Size, Position (above the icon,
  inside at the top, below the timer).
- **Group watcher** (its own card): the same **Icons** group (Width, Height,
  Spacing, Border size, colours, Fine border) and **Timer text** group (Font,
  Size, Outline, Position, Colour) as the main card, saved separately in
  `watchLook`, plus its own **Names** group: Show, Position (inside bottom,
  inside top, below the icon), Colour (class or white), Size, Letters. Names
  and list rows use the watcher's font and outline. A name inside at the top
  or bottom moves an inside timer to the other edge; a name below sits under
  a timer below. Raids keep their smaller tiles and no timers. Older test
  settings (one square **Icon size**, **Timers** off) carry over.

Every icon reserves the same label and timer rows, so icons stay on one line
whether or not each shows a label or has a menu. **Reset** restores the look too.
The card extension is generic: `element.styleGroups` (rows: slider, select with a
list or a function, toggle, colour) and `element.onLayoutReset`
(Config/EditMode.lua, Core/PositionManager.lua).

## Custom bars

Players build their own reminder bars: page section **Custom Bars** (after
**Look**), `Modules/BuffRemindersCustom.lua` (bars, placement, editing API,
the list of reminders) and `Config/BuffRemindersCustom.lua` (the section).
Without a custom bar the module looks and works as before. Bars are per
profile, so they travel with profile export and import; at most 8 bars with 12
reminders each.

- **Making a bar**: **Create New Reminder Bar** makes an empty bar and opens the
  list of reminders. **Create from Preset** offers **All** (every class: the
  Food buff plus the weapon enhancements your class has: Weapon oils and
  stones, Rogue poisons, Shaman imbues, Warlock Firestone or Spellstone),
  **Blessings** (Paladin: the Blessing reminder with one tile per group member,
  **Show** set to **Only in a group**) and **Totems** (Shaman: each element's
  totem). A preset fills only reminders the character can have; one already on
  another bar stays there and the status line names it. Nothing is created
  automatically.
- **Adding a reminder**: each bar has a tab (its name and how many reminders it
  holds) and a box of its reminders with a **+**. Clicking **+** lists every
  reminder in groups: your class's built-in reminders (a Shaman's are each
  element's totem), **General** (Food buff, Elixirs and flasks, Weapon oils and
  stones, Carrot on a Stick when carried), **On you now** (buffs on you, read out
  of combat), **Your spells** (helpful, non-passive spells in your spellbook)
  and **In your bags** (consumables with a use spell; food is left to the Food
  buff reminder). The right side of each row says **On Buff Reminders**, **On
  this bar**, **Already placed in <bar>** (greyed, can't be picked) or **Add as
  custom**. **Add by name or ID** takes a spell or item name or an ID (an ID is
  tried as a spell first). Dropping a spell from the spellbook or an item from
  your bags on the **+** adds it too.
- **One place per reminder**: a built-in reminder placed on a bar shows only
  there and leaves the main display (its icon, its group watcher row and its
  click button). **Remove**, a bar that is off (**Turn Bar Off**), a bar for
  other classes and **Delete Bar** give it back to the main display. Adding a
  built-in reminder that was switched off switches it on. The built-in chips
  above show the bar's name beside a placed reminder.
- **The reminder's settings** appear right under the bar when its slot is
  selected, with small **<** and **>** arrows to move it and **Remove**. Built-in
  reminders show their own choice (for example **Blessing to cast**, **Aura to
  cast**, the element's totem, **Food icon eats**); everything else stays in the
  sections above. Custom buffs: **Check** (**You**, **Each group member**, **One
  person in the group**), **Only my own cast**, **Warn before expiry** and **Also
  counts** (spell IDs). **Each group member** adds **Members to check** (class
  buttons; none chosen checks everyone). Custom items: **Applies to** (**You**,
  **Main-hand weapon**, **Off-hand weapon**), **Warn before expiry** and, on you,
  **Also counts**.
- **Bar settings**, below the bar maker: **Bar name** (Enter saves, up to 32
  letters), **Show** (**Always**, **Only in a group**, **Only in a raid**),
  **Classes** (chips; none chosen shows the bar for every class), **When**
  (**When Needed** by default, **When Needed (OOC)**, **Always Outside Combat**,
  **Always, Including Combat**), **Where** (**Everywhere** by default, or any of
  **Open World**, **Dungeons**, **Raids**, **Battlegrounds**; at least one),
  **Customize Look**, **Turn Bar Off** / **Turn Bar On** and **Delete Bar**
  (asks once more: **Click again to delete**). **Show reminder**, **While
  resting**, **Hide while mounted or flying** and **Hide while dead** stay
  module-wide; **Where to Show** and **When** above apply to the main display
  and the group watcher.
- **Edit Mode**: each bar is its own element, **Buff Reminders: <bar name>**,
  with its own position (`positions["buffRemindersCustom:<id>"]`) and Style
  card: **Display** (Grow, Spacing, Menus open, **Bar title**, Glow, Sound),
  **Icons**, **Timer text**, **Hand labels** and **Member tiles** (Tile width,
  Tile height, Tile spacing, Show names, Name position, Name colour, Name size,
  Letters). A new bar copies the main display's look; **Reset** copies it
  again. Bars start with no background, like the main display.
- **Drawing**: a bar draws its optional title, its icons, then a row of member
  tiles per group reminder (one tile per member, names in class colour, dead
  members crossed out; custom group buffs skip offline members). Menus open from
  the bar's own edge in its own **Menus open** direction.

How custom entries work (`M:CustomSpec`): they become reminder specs in the
same shape as the built-in ones, so reading, combat estimates, clicks and the
group watcher treat them alike.

- **Buff**: present when an aura with one of its spell IDs or the spell's name
  is on you (or on each member, or on anyone in the group), plus **Also
  counts**. The click casts the highest rank you know: the saved spell, the ID
  `C_Spell.GetSpellIDForSpellIdentifier` returns for its name, and the highest
  spellbook entry with that name (`C_SpellBook.GetSpellBookItemInfo`), searched
  from the top as `M:Best` does. Hidden until learned; dimmed without mana.
- **Item**: present while the aura of its use spell (`C_Item.GetItemSpell`) is on
  you; the click uses the item; dimmed or hidden with none in your bags.
- **Weapon enhancement**: a temporary enchant on the chosen hand
  (`C_Item.GetWeaponEnchantInfo`, readable in combat); the click uses the item on
  that weapon slot (`target-slot` 16 or 17).
- Saved entries hold IDs, never names, so bars work in every client language.

Saved data, validated by `BuffRemindersData.InitializeCustom` (invalid data is
refused, never reset; an unknown built-in key from a later version is kept and
ignored):

```lua
custom = { nextId = 3, bars = {
  { id = 1, name = "Blessings", enabled = true, classes = { PALADIN = true },
    when = "needed", group = "group",            -- group: the Show setting
    where = { world = true, dungeon = true, raid = true, battleground = true },
    look = { ... }, watchLook = { ... },         -- main look keys + title; tile look
    entries = { { kind = "builtin", key = "blessing" },
      { kind = "buff", uid = 2, spell = 20217, check = "members", mine = true,
        classes = { WARRIOR = true }, also = { 25898 }, warn = 0 },
      { kind = "item", uid = 4, item = 13452, also = {}, warn = 0 },
      { kind = "weapon", uid = 5, item = 12643, hand = 1, warn = 0 } } } } }
```

Bars and custom entries share one id counter that never goes back, so a new
bar never inherits a deleted bar's Edit Mode position.

Unknowns for custom bars (in-game checks B36-B47):

- Whether `GetSpellIDForSpellIdentifier` returns your highest rank for a name
  (the spellbook search covers it either way).
- Whether every consumable's aura is its use spell (**Also counts** covers the
  exceptions).
- Whether several Paladins' blessings stack on one player on Forever (the
  Blessing reminder keeps its "only your own" rule).

## Carrot on a Stick

Not a buff, but on the same display, under **General**. It only appears while
Carrot on a Stick (item 11122) is worn or in your carried bags, read by the
addon's own bag scan (a copy in the bank, or one the game's item count reports
elsewhere, never shows it; nor does the Layout preview without one):

- **Mounted, carrot in your bags**: **Equip** (red). Left-click equips it into an
  empty trinket slot, else the slot it was in last, else Trinket 2.
- **Not mounted, carrot worn**: **Remove** (gold). Left-click puts back the
  trinket it replaced, if that trinket is in your bags; otherwise it still
  reminds and the tooltip says to change it in the character window.
- What it replaced is learned however the carrot went on (click or by hand) and
  saved per character (`lastUsed.carrotSwap`, `lastUsed.carrotSlot`).
- Never in combat (trinkets can't be changed then) and never on a flight path.
  In combat its place stays empty, so the other icons stay over their buttons.
- **Hide While Mounted** (on by default) hides every other reminder while
  mounted, but not this one. Right-click dismisses it until it changes state.
- The swap uses `EquipItemByName` from the icon's own click (not protected out
  of combat), so it needs no secure button.

## Rogue Tools (retired)

Rogue Tools (`foreverRogue`) is retired: Buff Reminders covers its Poison
Reminder (per hand, time and charge thresholds, When, right-click dismissal)
and its Quick Poisons (the poison corner-tab menu; click applies the last
poison used on that hand). Its module files, page, two Layout displays and
tests are removed; `addon.retiredModules.foreverRogue="buffReminders"` lets
old exported profiles import. Its saved table is never written or removed.

A profile whose Buff Reminders settings were never set up adopts, once
(`D.AdoptRogue`, marker `rogueAdopted`): Rogue Tools' switch (on turns Buff
Reminders on), time and charge thresholds, Use Time/Charge Threshold, When
and right-click dismissal. It runs in `OnInitialize` before the saved switch
is applied, and in profile validation, so imports adopt too. Turning Buff
Reminders off later sticks.

## Data and open questions

Spell ranks come from the Forever trainer catalogs
(`Modules/ForeverClassTrainingCatalog*.lua`). Needs in-game confirmation:

- Forever food auras 1248406, 1249517, 1249519–1249521, 1225778/80/82, 1294007
  (Wowhead Forever data) and whether all read as food buffs; matching also uses
  their aura names.
- Forever foods other than Poached Sunscale Salmon and Grilled Squid: whether
  their use spell is also named Nutritious Food (the tooltip "eating" check
  backs it up either way).
- Elixir and flask aura IDs are Classic values.
- Poisons, Shaman imbues and Firestone/Spellstone are assumed to be the Imbue
  enchant type and oils/stones the Temporary type; Forever lets several stack.
- Firestone/Spellstone: in Classic these are off-hand items, and a secure "item"
  click would equip them instead of applying them. Forever reportedly made them
  weapon imbues; the reminder is opt-in until this is confirmed.
- Firestone/Spellstone duration; Water Shield (408510) availability; top ranks
  missing from the catalog (25289, 25290, 25291, 25359, 25361).
- Whether `UNIT_SPELLCAST_SENT` gives your target's name in combat.
- Whether casting a Shaman off-hand imbue needs a second cast (the click casts
  the spell; the client picks the weapon).
- Making one: whether `CraftRecipe` from a timer after `OpenTradeSkill` crafts
  (Hemlock Forever, an open-source Forever poison addon, reports it does; the
  fallback covers it if not), whether `GetRecipeInfo`/`IsPlayerSpell` report
  learned recipes with the window closed, and the Enchanting and Blacksmithing
  skill line IDs (333, 164; only Poisons 40 is confirmed for Forever).

## Validation

`python tests/buff_reminders.py` (Mage timing/combat/resources/modes/Layout/
page/validation, Shaman totems and imbues, Paladin watcher and deaths, Warlock
Soulstone, group watcher look, retired Rogue Tools adoption and import, making
one: poison and oil crafts, Warlock stones, solo Soulstone),
`python tests/buff_reminders_custom.py` (custom bars: validation, presets,
placement, custom buffs, items and weapon enhancements, member tiles and class
filters, per-bar When, Where and Show, click pools and frozen combat layouts,
Edit Mode cards, export and import, the settings section),
`python tests/smoke.py`, the full suite
and `python tools/build_release.py`.

## In-game checks

| Check | Navigation | Action | Required state | Confirmation |
| --- | --- | --- | --- | --- |
| B1 Turn on | `/ptg` → sidebar **Buff Reminders** | Click the page header switch on | Out of combat; client restarted once after updating | Missing buffs for your class appear as icons below the middle of the screen; nothing from other classes |
| B2 Your class only | `/ptg` → sidebar **Buff Reminders** → **[Class] Buffs** group | Read the chips | Out of combat | Only your class's buffs are listed, e.g. Mage: Arcane Intellect, Armor, Dampen or Amplify Magic |
| B3 Expiring | **Reminder** group → **Warn before expiry** → **15 min before** | Cast a 30–60 minute self buff, e.g. Arcane Intellect | Out of combat | The icon shows a gold frame and a timer such as `14m`; it disappears once more than 15 minutes are left |
| B4 Combat estimate | (display on screen) | With an expiring reminder shown, pull a mob | Enter combat | The timer keeps counting with no mark in front; after combat it shows the exact time again |
| B5 Click to reapply | (display on screen) | Left-click a missing reminder icon | Out of combat, enough mana, **Left-click reapplies** on | Your highest rank is cast on you and the icon disappears |
| B6 Click in combat | (display on screen) | As a Warrior, let Battle Shout run low before a pull; click its icon during combat | In combat | Battle Shout is cast; the icon stays in place, faded, until combat ends |
| B7 Dismiss | (display on screen) | Right-click a reminder; then `/reload` | Out of combat | The icon hides; it returns after the reload or a loading screen |
| B8 Resources | **Reminder** group → **Can't apply it** | As a Rogue with no poisons, try **Dim the reminder** then **Hide the reminder** | Out of combat | Dim: the poison icons are grey; Hide: they disappear. Running out of mana only ever dims |
| B9 Text | **Reminder** group → **Display** → **Text** | Remove both poisons (Rogue) | Out of combat | One line reads `Poison Missing (MH/OH)` |
| B10 Totems | **Shaman Buffs** group → **Water totem** → **Mana Spring Totem**; **Several totems missing** → **One Totems Missing icon** | Stand without totems; click the icon twice | Shaman, out of combat | One **Totems Missing** icon; each click drops the next missing totem; placed totems clear |
| B11 Group watcher | Layout display **Buff Reminders: Group** | Join a party as a Paladin (or Priest, Mage, Druid); click a member's icon | Out of combat | One icon per member with their name in class colour; the click blesses/buffs that player and the icon clears |
| B12 Soulstone | (display on screen) | As a Warlock in a party, target a healer and click **Soulstone**; then clear your target and click again (with a new stone) | Out of combat, Soulstone in bags | The stone goes on your target; with no target, on you. The icon shows who has it |
| B13 Layout card | Window header **Layout** → click **Buff Reminders** | Open **Display**, set **Grow** to **Down** and **Icon size** to 52; click **Reset** | Out of combat | Icons stack downward at the larger size; Reset returns them to the default row |
| B14 Rogue Tools retired | `/ptg` → sidebar | Look for **Rogue Tools**; open **Buff Reminders** → **Rogue Buffs** | Rogue, out of combat | No Rogue Tools page or Layout displays remain; Buff Reminders is on with your poison reminders and the same time and charge warnings Rogue Tools had |
| B16 Poison menu | (display on screen) | As a Rogue with two poison families in your bags, click the round arrow button at the **MH** icon's bottom-right corner; pick a different poison | Out of combat | A menu opens above the whole display (not over any icon) listing each poison with its count on the icon and a check beside the last used; hovering a row shows the poison's tooltip; the pick is applied and the next plain click on **MH** applies the same poison |
| B17 Remembered | (display on screen) | After B16, type `/reload`; log out and back in; check another character | Out of combat | The **MH** click still applies your pick after each; another character keeps its own |
| B18 Food menu | (display on screen) | With no food eaten yet, click the food icon; pick a food; later click the icon again | Out of combat, food in bags | First click opens the food menu with a note; the pick is eaten; the next click eats the same food |
| B19 Learn food | (display on screen) | Pick food A from the food icon's corner tab menu; eat a different food B straight from your bags; then click the food icon. In **Buff Reminders** > **General**, set **Food icon eats** to **Last food eaten** and click the food icon again | Out of combat, both foods in bags | The first click eats A and A stays checked in the menu; after the setting change the icon shows and eats B |
| B20 Icon and text options | Window header **Layout** → click **Buff Reminders** | Open **Icons**: set Width 52, Height 30, Border size 2, change **Missing**; open **Timer text**: pick a font, **Thick** outline, **Inside, centre**; open **Hand labels**: **Main Hand / Off Hand** | Out of combat | Icons resize (art stays square), borders thicken and recolour, timers change font and position, labels read Main Hand / Off Hand; icons stay on one line; **Reset** restores everything |
| B21 Menus in combat | (display on screen) | Open a menu, then pull a mob | Enter combat | The menu and the corner tabs disappear at once; tabs return when combat ends |
| B22 Group watcher look | Window header **Layout** → click **Buff Reminders: Group** | In a party as a Paladin (or Priest, Mage, Druid): open **Icons**, set Width 40, Height 26, change **Missing**; open **Timer text**, set **Below icon** and **Thick**; open **Names**, set **Below icon** | Out of combat | Tiles resize (art stays square) and recolour; timers sit under each tile with the name under the timer; the main display is unchanged; **Reset** restores the group look |
| B23 Dismiss in combat | (display on screen, two or more reminders up) | Enter combat, then right-click the first reminder | In combat, **When Needed** (not OOC) | The icon hides at once; the others stay where they were; after combat it stays hidden until the next loading screen |
| B24 Food in bags | (display on screen) | Log in (or `/reload`) with food in your bags and no food buff; then click the food icon's corner tab. Then, without reloading, buy or loot a different food, and eat or sell the last of one | Out of combat | The food icon is not dimmed within a few seconds and the menu lists your foods, not drinks; the new food appears and the used-up one disappears within a second, with no reload. If it stays dimmed, run `/run for b=0,4 do for s=1,C_Container.GetContainerNumSlots(b) do local i=C_Container.GetContainerItemID(b,s) if i then local _,_,_,_,_,c,u=C_Item.GetItemInfoInstant(i) if c==0 then print(i,u,C_Item.GetItemSpell(i)) end end end end` and report the lines |
| B25 Carrot on a Stick | (display on screen) | With Carrot on a Stick in your bags, mount; click **Equip**; dismount; click **Remove**; mount again and enter combat | Out of combat for the clicks, then in combat | Mounted: only the carrot reminder shows and the click equips it; dismounted: **Remove** shows and the click puts your old trinket back; in combat the carrot reminder is gone and other icons don't move |
| B25b No carrot, no icon | (display on screen) | On a character with no Carrot on a Stick in their bags (bank it, or use one without), mount; then open **Layout** | Out of combat | No carrot reminder while mounted, and no carrot sample in Layout |
| B26 Menu look | (display on screen) | With the **Blizzard** interface theme, hover the round arrow button on an icon, click it, hover a row, then pick one | Out of combat | The button glows on hover, points toward the menu and looks pressed while it is open; the menu has the stock tooltip border, gold title, a check beside the last used, counts on the icons and the item's own tooltip on hover |
| B27 Poison warning units | `/ptg` → sidebar **Buff Reminders** → **Rogue Buffs** group | Drag **Poison time warning** all the way left; then type 3 in its box and press Enter | Rogue, out of combat, **Time reminder** on, a poison chip on | The box reads 1, then 3, with **min** after it; **Poison charge warning** shows **charges** after its box; a poison with under 3 minutes left now shows its warning |
| B28 Make a poison | (display on screen) | As a Rogue with no poison of the **MH** icon's family in your bags but its reagents (e.g. Dust of Decay and an Empty Vial for Instant Poison), hover the **MH** icon, then left-click it; then left-click it again | Out of combat, standing still, **Left-click makes one** on, recipe learned | The icon is not dimmed and its tooltip says "left-click to make <poison>"; the click opens the Poisons window, crafts one and closes the window when the cast ends; the second click puts the poison on your main hand. If the window stays open with a chat line "press Create…", report it |
| B29 Finished first | (display on screen) | With one finished poison of that family in your bags and the reagents too, left-click the **MH** icon | Out of combat | The poison is applied straight away; nothing is crafted and no window opens |
| B30 Make from the menu | (display on screen) | Click the round arrow button at the **OH** icon's bottom-right corner; look for the **Make one** group and click a row | Out of combat, reagents for a poison you have none of | The menu lists **Make <poison>** rows with how many you can make; clicking one crafts it and the next plain click on **OH** applies that poison |
| B31 Your window stays | Open the Poisons profession yourself (your usual Professions button or key) | Leave the window open and left-click a poison icon that will make one | Out of combat | The poison is crafted in the open window and the window stays open afterwards |
| B32 Create Firestone | `/ptg` → sidebar **Buff Reminders** → **Warlock Buffs** chips → **Firestone or Spellstone** on; **Stone to use** → **Firestone** | Left-click the stone icon; then left-click it again | Warlock, out of combat, no Firestone in bags, a Soul Shard, Create Firestone learned | The first click casts Create Firestone (highest rank you know); the second applies the stone to your weapon |
| B33 Soulstone solo | `/ptg` → sidebar **Buff Reminders** → **Warlock Buffs** → **Soulstone when solo** | Turn it on while solo; left-click the Soulstone icon | Warlock, out of combat, a Soul Shard or a Soulstone | Off: no Soulstone reminder while solo. On: it shows (**Create Soulstone** with only a shard); the click creates one, the next click puts it on you (or your friendly target) |
| B34 Weapon oil | `/ptg` → sidebar **Buff Reminders** → **General** chips → **Weapon oils and stones** on | After using an oil once (so it's the last used), use up the rest; with its reagents in your bags, left-click the oil icon | Out of combat, Enchanting recipe learned | The Enchanting window opens, one oil is crafted and the window closes; the next click applies it |
| B35 Switched off | `/ptg` → sidebar **Buff Reminders** → **Reminder** group → **Left-click makes one** off | Repeat B28 | Out of combat | Nothing is crafted; the poison icon is dimmed (or hidden with **Can't apply it** → **Hide the reminder**) and the click opens the poison menu |
| B36 New bar | `/ptg` → sidebar **Buff Reminders** → **Custom Bars** | Click **Create New Reminder Bar**, then pick **Paladin aura** (or any of your class's reminders) in the list | Out of combat, module on | A tab **New Bar 1** appears; the reminder sits in the bar's box with its settings under it; it is gone from the main display and shows on its own bar when due |
| B37 Placed elsewhere | **Custom Bars** | With a second bar selected, click **+** and find the reminder from B36 | Out of combat | The row is greyed and reads **Already placed in New Bar 1**; clicking it only shows "Remove it there first." |
| B38 Presets | **Custom Bars** → **Create from Preset** | Pick **All**; as a Paladin also **Blessings**, as a Shaman **Totems** | Out of combat | **All** holds Food buff and your weapon enhancements; **Blessings** holds Blessing and shows a tile per party member only in a group; **Totems** holds the four element totems |
| B39 Custom buff | **Custom Bars** → bar's **+** → **Your spells** (or **On you now**) | Pick a buff spell; let it run out; click the icon | Out of combat | The icon shows **Missing** with the spell's icon; the click casts your highest rank on you and the icon clears |
| B40 Group buff | Select the custom buff from B39 → **Check** → **Each group member**; **Members to check** → one class | Join a party with that class and another | Out of combat | Tiles appear under the bar only for members of the chosen class; clicking a tile buffs that player |
| B41 Item | **Custom Bars** → bar's **+** → **In your bags** | Pick an elixir or flask; drink one | Out of combat | Before: the icon shows **Missing** with the count in bags; after drinking it clears; with none left it dims (or hides with **Can't apply it** → **Hide the reminder**) |
| B42 Weapon stone | Select an item → **Applies to** → **Off-hand weapon** | With a stone or oil in your bags and an off-hand weapon, click the icon | Out of combat | The item is used on the off-hand weapon and the icon clears while the enchant lasts |
| B43 Drop and name | **Custom Bars** | Drag a spell from the spellbook onto the **+**; then type a spell name in **Add by name or ID** and press Enter | Out of combat | Both are added as custom buffs |
| B44 Bar rules | Bar settings → **Show**, **Classes**, **When**, **Where** | Set **Where** to **Dungeons** only; then **Classes** to another class; then **When** to **When Needed (OOC)** and pull a mob | Out of combat, then combat | The bar hides in the open world; with another class chosen it hides and its built-in reminders return to the main display; with OOC it hides in combat |
| B45 Edit Mode | Bar settings → **Customize Look** | Change **Grow**, **Width** and **Bar title**; drag the bar; click **Reset** | Out of combat | Only that bar changes and moves; the main display is unchanged; **Reset** copies the main display's look back |
| B46 Combat | (bars on screen) | With an expiring custom reminder up, pull a mob; click the icon | In combat | The bar's icons keep their places, the timer keeps counting with no mark in front, and the click still applies it |
| B47 Off and delete | Bar settings | Click **Turn Bar Off**; then **Turn Bar On**; then **Delete Bar** twice | Out of combat | Off: the bar hides and its built-in reminders show on the main display; on: back on the bar; the first **Delete Bar** click reads **Click again to delete**, the second deletes and returns the reminders |
| B15 Food aura | (display on screen) | Eat a Forever food; if the Food buff reminder stays, run `/run for i=1,40 do local a=C_UnitAuras.GetAuraDataByIndex("player",i,"HELPFUL") if not a then break end print(a.name,a.spellId) end` | Out of combat | The reminder clears once fed; otherwise report the printed food aura name and ID |

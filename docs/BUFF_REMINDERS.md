# Buff Reminders

Module `buffReminders`, title **Buff Reminders** (Quality of Life), off by
default. It warns when your class buffs, poisons, imbues, totems, group buffs
or food are missing or about to run out, and can reapply them with a click.
With none of a reminder's item carried, the click can make one (poisons, weapon
oils, sharpening stones, Warlock stones); see [Making one](#making-one).
Every class sees only its own buffs plus the general ones (food, elixirs,
weapon oils and stones for each hand).

Status: mock-tested (`tests/buff_reminders.py`, `tests/buff_reminders_custom.py`,
`tests/buff_reminders_builder.py` plus the full suite). The page opens with the
[reminder bar builder](#the-reminder-bar-builder); players can also build their
own bars ([Custom bars](#custom-bars)). Native
behaviour, secure casting and the Forever-only IDs below need in-game checks.
New TOC files: restart the client once after updating, then `/reload` out of
combat works for later changes.

## What it reminds about

| Class | Reminders (default on unless marked opt-in) | Detected by |
| --- | --- | --- |
| All | Food Buff (any Well Fed or Forever food aura); Elixirs and Flasks (opt-in; only while an elixir or flask is in your bags: a Consumable listed as Elixir or Flask, or one whose use spell is a known elixir buff); Main-Hand Oil or Stone and Off-Hand Oil or Stone (opt-in, one reminder per hand; only while an oil or stone is in your bags, or you can make one with **Left-Click Makes One** on; the off-hand one only while the off hand holds a weapon, so never with a shield, a held-in-off-hand item or a two-hander); Carrot on a Stick (only if you own one) | Aura; weapon enchant (Temporary); trinket slots and mounted state |
| Warrior | Battle Shout; Ammo (opt-in) | Aura; equipped ammo count, with a bow, crossbow or gun and its arrows or bullets equipped or in bags |
| Paladin | Blessing (yours, on you); Paladin Aura; Righteous Fury (opt-in) | Aura, "one active" check |
| Hunter | Aspect; Trueshot Aura; Pet; Ammo (warns at 200 or fewer) | "One active" check, aura, pet unit, equipped ammo count, with a bow, crossbow or gun and its arrows or bullets equipped or in bags |
| Rogue | Main-Hand Poison; Off-Hand Poison; Ammo (opt-in) | Weapon enchant (Imbue); equipped ammo count, with a bow, crossbow or gun and its arrows or bullets equipped or in bags |
| Priest | Power Word: Fortitude; Inner Fire (warns at 5 charges); Fear Ward; Divine Spirit, Shadow Protection, Shadowform (opt-in) | Aura |
| Shaman | Main-Hand and Off-Hand Imbue; Elemental Shield (warns at 1 charge); one totem per element you pick (Air defaults to Windfury Totem) | Weapon enchant (Imbue), aura, totem slot |
| Mage | Arcane Intellect; Armor; Mana Gem (none carried); Dampen or Amplify Magic (opt-in) | Aura; bags |
| Warlock | Demon Armor (or Skin); Demon; Soulstone (in a group only, unless **Soulstone When Solo** is on); Healthstone (none carried); Firestone or Spellstone (opt-in) | Aura, pet unit, group aura, bags, weapon enchant |
| Druid | Mark of the Wild; Omen of Clarity; Thorns (opt-in, on whoever you cast it) | Aura, group aura |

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
at 45 s), or the fixed time chosen in **Warn Before Expiry** (a reminder's own **Warn
Before Expiry** in its popout comes first). Poisons use **Poison Warn Before
Expiry** and **Poison Warn at Charges** unless their popout sets their own.

## Resources

When you can't apply a reminder it is dimmed (default) or hidden (**Can't apply
it**). Out of mana or rage always dims, never hides, since it passes. Spells use
`C_Spell.IsSpellUsable` (`insufficientPower`); items use `C_Item.GetItemCount`
(poisons, oils, stones, food, Soulstones, Soul Shards). Soulstone shows
**Create Soulstone** with only a shard, and dims or hides with neither. A
poison, oil or stone reminder with none carried that can be made now (see
[Making one](#making-one)) is not dimmed or hidden.

## Click to reapply

`Modules/BuffReminders/Secure.lua`: a separate layer of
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

## Oils and stones per hand

Two reminders share the oil and stone list: **Main-Hand Oil or Stone** (saved
key `weaponOil`, formerly shown as Weapon Oils and Stones) and **Off-Hand Oil or
Stone** (`weaponOilOff`). Each has its own switch, bar place, slot settings,
corner-tab menu and last-used pick, reads its own hand's Temporary enchant and
applies to its own slot (16 or 17). The game decides whether an item fits the
weapon; the addon does not filter by weapon type.

- **Off hand**: shows only while the off-hand slot holds a weapon.
- **Text**: both hands missing read as one line, `Oil Missing (MH/OH)`.
- **Adoption, once**: a saved table without the off-hand switch takes the
  main-hand switch, and the off-hand reminder is placed right after the
  main-hand one: on its custom bar while the bar has room, otherwise after it in
  the main display order (`D.PlaceOffHandOil`). New players get both off.

## Making one

`Modules/BuffReminders/Craft.lua`. Setting: **General** tab → **Reminders** → **Left-Click
Makes One** (on by default). Finished items always come first: the click only
makes one when the reminder's own item (the hand's poison family, the stone you
use, the hand's last oil or stone) is not in your bags. One per click; the next click applies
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

`Modules/BuffReminders/Menu.lua`. Every reminder with a choice (poison per hand,
food, Shaman imbue per hand, oil or stone per hand, Firestone/Spellstone, blessing,
Paladin aura, aspect, Mage armor, demon, totem per element):

- **Click** applies what you used last for that icon: the poison family last put
  on that hand (best rank carried), the food picked in its menu (see **Food
  Icon Eats**), the hand's last oil or stone. Until you pick one for the off
  hand, **Off-Hand Oil or Stone** uses the main hand's.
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
  in the direction set by **Menus Open** (**Icon** tab), flipping when there's no room, so it
  never covers a reminder.
- **Memory**: item picks (poisons, food, oils and stones, imbues per hand) are saved
  per character in `lastUsed[characterGUID]`, so they survive `/reload`, loading
  screens and logouts. Spell picks are the saved choices. Eating food or
  applying a poison yourself also updates it (best effort: a food whose count
  dropped right after you started eating, or a poison whose count dropped as a
  hand gained a new poison).
- **Food Icon Eats** (the Food Buff icon's popout → **Application**): **Food
  Picked in Its Menu** (default) or **Last Food Eaten**. Food keeps
  two values per character: `lastUsed[guid].foodPick` (the menu pick) and
  `lastUsed[guid].food` (the last food eaten, learned from your bags). With the
  default, eating other food (bread to heal, conjured food) never replaces the
  pick; before any menu pick (including saves from older versions) the last
  food eaten is used. **Last Food Eaten** is the earlier behaviour.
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

## The settings page

`/ptg` → sidebar **Buff Reminders**. The page opens with the **Reminders
Preview** builder pinned at the top (`PlayTheGameTools_Options/Modules/BuffReminders/Builder.lua`); the
settings scroll below it and never move it. The builder has a fixed height
(head, a 118 px preview and a status line, about 216 px) whatever bar, zoom or
sample is picked, and the fold plus beside its title shrinks it to its head row.

### The reminder bar builder

- **Head**: the title **Reminders Preview**, a small line "Configure each icon
  individually by clicking on it. Otherwise icons follow the settings of the
  entire reminder bar.", and on the right **Bar** (the bar being edited),
  **Condition** (**When Needed**, **When Needed (OOC)**, **Always Outside
  Combat**, **Always, Including Combat**), **Most Urgent Only** and **Bar On**.
- **Bar** menu: **Bars · 2 of 8 Bars** (the main display **Buff Reminders**
  first, then each custom bar with its count, marked **Off** when off),
  **Create** → **New Empty Bar**, and **From Preset** (see [Presets](#presets)).
- **Preview**: the selected bar drawn with its real look across the whole
  preview, its title (custom bars with **Show Bar Title** on) small at the top center.
  An empty bar shows its **+** at real size with "Empty bar. Press + to add its
  first reminder." under it. In its corners: top left **Where** (a dropdown reading e.g. **Where:
  Everywhere** or **Where: Open World +1**; its list has a check beside
  **Everywhere**, **Open World**, **Dungeons**, **Raids** and **Battlegrounds**,
  stays open while you pick, and picking one place from Everywhere keeps only it;
  at least one stays on), top right **Sample** (**Mixed States**, **Live
  Countdown**, **All Missing**), bottom left the zoom chips **1x**, **1.1x**, **1.2x** (1.2x at first), and
  for a custom bar bottom right **Delete Bar** (click twice: **Click Again**).
  A bar too big for the chosen zoom shows at the largest size that fits, kept
  clear of the corner controls, and **Fit 0.9x** (for example) shows under the
  preview's right edge. A vertical bar (Grow **Vertical ...**) puts the head and
  those controls beside the preview. One status line under it says what the last
  action did.
- **+** at the end of the bar opens the list of reminders: your class's
  reminders, **General**, and on custom bars **On You Now**, **Your Spells** and
  **In Your Bags**, with a search box (on a custom bar Enter adds a typed spell or
  item name or ID). Each row says **On This Bar** (greyed), **On <bar> · Moves
  Here** (picking it moves it from that bar to this one, keeping its own
  settings; on the main display it comes back from its bar), **On Buff Reminders
  · Moves Here**, **Turns It On** (main display, a reminder switched off) or
  **Add as Custom**. A spell or item dropped on **+** or the preview is added to
  a custom bar (or moved there from another bar); the main display takes
  built-in reminders only. Clicks inside the list, its search box and the other
  popouts never close them; a click anywhere else does.
- **Dragging** an icon moves it (a gold marker shows where it lands); the main
  display's order is saved too (`mainOrder`).
- **Clicking an icon** opens its popout (`PlayTheGameTools_Options/Modules/BuffReminders/SlotMenu.lua`):
  its icon and name, **<** / **>** (Move Earlier / Move Later), **Remove** (off
  the main display it switches the reminder off; off a custom bar a built-in
  goes back to the main display) and **X**. Three tabs:
  - **Reminder**: **Warn Before Expiry** (**Bar Setting**, **Automatic (25%, Up
    to 5 Min)** or **N Min Before**), **Warn at Charges** (reminders with
    charges, poisons and ammo), **Condition** (**Bar Setting** or one of the
    four) and **When to Show** (**Always**, **Group**, **Raid**).
  - **Application**: what the click applies: the choice (**Blessing to Cast**,
    **Aura to Cast**, **Aspect to Cast**, **Imbue to Cast**, **Shield to Cast**,
    **Armor to Cast**, **Demon to Summon**, **Main-Hand Poison**, **Off-Hand
    Poison**, **Stone to Use**), a totem element's totem, or **Food Icon Eats**
    (**Food Picked in Its Menu**, **Last Food Eaten**). Custom buffs add **Check**
    (**You**, **Each Group Member**, **One Person in the Group**), **Only My Own
    Cast**, **Also Counts** and, for **Each Group Member**, **Members to Check**
    (class chips; none chosen: everyone). Custom items add **Applies To**
    (**You**, **Main-Hand Weapon**, **Off-Hand Weapon**).
  - **Alerts**: **Glow** (**Off**, **Under 30 Sec**, **Under 1 Min**, **Under 2
    Min**, **Under 3 Min**, **Under 5 Min**, **Whenever Expiring**), **Glow
    Style**, **Glow Color**, **Sound**, **Show Time**, **Show Charges** and **Show
    State Text**. A value changed from the bar's shows a gold dot and
    **Reset**; the tab reads **Alerts · N**; **Use Bar Settings** resets them all.
  The **+** list and the popouts open just under the preview (above it when the
  screen has no room), lined up with the icon clicked, at the page's size
  whatever the zoom. Sizes, fonts and positions are bar-wide, on the page below. Popouts close on
  a click outside them, a bar switch, folding, leaving the page and combat.
- Out of combat only: in combat every builder control is disabled and popouts
  close.
- Search: each reminder's name (for example "arcane intellect") selects the bar
  it is on and opens its popout on **Application**.

### Settings below the builder

Three tabs under the builder: **General** (selected first), **Icon** and
**Text**. Only the selected tab's sections show (one scroll; the tab is
remembered for the session), and a settings search switches to the tab of the setting it finds.
Each section folds with the sidebar's spinning plus. **Icon**, **Text**, **Glow &
Sound** and **Bar** edit the bar picked in the builder; the rest are
module-wide unless noted.

**General** tab:

- **Bar**: custom bars **Bar Name** (the field right after its label; Enter or clicking away saves) and **Show Bar Title** (the bar's name above its icons on screen); the main
  display **Show As** (**Icons**, **Text**); **Use Bar Default** (the bar's look
  back to Bar Default; icons' own settings are kept), **Move in Layout**, and for
  custom bars **Turn Bar Off** / **Turn Bar On** and **Delete Bar** (asks once
  more: **Click Again to Delete**; the preview has its own **Delete Bar** too).
- **Reminders**: **Time Reminder**, **Charge Reminder**, **Left-Click
  Reapplies**, **Right-Click Dismisses**, **Left-Click Makes One**, **Warn
  Before Expiry**, **Can't Apply It** (**Dim the Reminder**, **Hide the
  Reminder**); Shamans **Several Totems Missing**; Rogues **Poison Warn Before
  Expiry** (1–20 min) and **Poison Warn at Charges** (5–25); Warlocks
  **Soulstone When Solo**; **Restore Dismissed**.
- **Glow & Sound**: **Glow** (as in Alerts), **Glow Style** (**Border Pulse**,
  **PTG Glow**, **Pixel**, **Blizzard Proc** when the client has its art; no
  other addon needed), **Glow Color**, **Sound** (**None**, the game's raid
  warning, ready check, alarm and whisper sounds when present, and every
  LibSharedMedia sound). A sound plays once when a reminder appears.
- **Visibility**: custom bars **When to Show** and **Classes** (none chosen:
  every class); **While Resting** (**Show**, **Hide**, **Only While Resting**),
  **Hide While Mounted**, **Hide While Dead**.
- **Group Watcher** (main display): **Watch My Buffs on Group Members**,
  **Watcher Shows** (**Icons with Names**, **List**), **Customize Group
  Watcher**.

**Icon** tab:

- **Icons**: **Width**, **Height**, **Spacing**, **Grow** (**Horizontal
  Centered**, **Horizontal Right**, **Horizontal Left**, **Vertical Centered**,
  **Vertical Down**, **Vertical Up**), **Menus Open** (corner-tab menus: **Up**,
  **Down**, **Left**, **Right**).
- **Border**: **Border Style** (**Solid** or any LibSharedMedia border),
  **Border Size**, **Show Fine Border**, **Border Colors** (**Missing**,
  **Expiring**, **Fine**).

**Text** tab:

- **Text**: **Font** (game, chat and every LibSharedMedia font), **Outline**
  (**None**, **Outline**, **Thick**).
- **Time Text**, **Charge Text**, **State Text** (the **Missing** / **Expiring**
  word) and **Hand Labels**, each with **Show ...** (**Show Time**, **Show
  Charges**, **Show State Text**, **Show Hand Labels**), **Size**, **Position**
  (**Top Left**, **Top Right**, **Top**, **Center**, **Bottom Left**, **Bottom
  Right**, **Bottom**, **Below Icon**, **Above Icon**), **Fine Tune** (< ^ v >
  move it one unit, -20 to 20, with **Reset**) and its color. Time **Color**: **By
  Time Left** (**2 Min or Less** red, **5 Min or Less** yellow, **Longer**
  white) or **One Color**. State Text: **Wider Than Icon** (**Fit the Icon**:
  the size steps down until the word fits inside the icon; **Reserve Space**;
  **Let It Overlap**) and **Color** (**Missing / Expiring Colors** or **White**).
  Hand Labels: **Label Text** (**MH / OH**, **Main Hand / Off Hand**). Texts
  sharing an inside position stack; a centered time moves clear of a corner
  charge count. Totems say **Missing**.

### Bar Default

Every bar's look starts as **Bar Default** (`D.LOOK`, `lookVersion=2`): icons
40×32, spacing 2, **Horizontal Centered**, a solid 1 px border snapped to whole
screen pixels at any UI scale (`IconKit.Snap`, `PixelUtil`), time 16 centered
and colored by time left, charges 10 top right, Missing / Expiring 12 below the
icon fitted to its width, outline on, no glow and no sound. A look saved before
Bar Default (no `lookVersion`) switches to it once at load; this was approved
because the builder look had not shipped. Bars made later copy Bar Default.

### Layout

Two built-in displays, **Buff Reminders** and **Buff Reminders: Group**, plus
one per custom bar (**Buff Reminders: <bar name>**). The look is on the page;
Layout keeps position, Scale, Opacity, Text size and Background (none by
default). The group watcher's card keeps its **Icons**, **Timer text** and
**Names** groups (`watchLook`); a custom bar's card keeps **Member tiles**.
**Reset** on a card restores the watcher or tile look; **Use Bar Default** on
the page restores a bar's look.

### Glows

`Shared/Kit/IconKit.lua` (ported from ModeUI's Kit, same author) draws the glows on
the addon's own frames: **Border Pulse** (the edge pulses), **PTG Glow** (a soft
glow past the icon from four gradient strips), **Pixel** (lines run round the
edge from one shared ticker, at most 30 times a second, only while one shows)
and **Blizzard Proc** (the action bar's proc loop FlipBook,
`UI-HUD-ActionBar-Proc-Loop-Flipbook`; offered only when the client has the
atlas). Pulses and the FlipBook are AnimationGroups. Nothing is protected.

## Presets

**From Preset** in the Bar menu lists only presets your character can use, so a
Paladin never sees Shaman presets. No reminder is in two presets.

| Preset | Who sees it | Reminders |
| --- | --- | --- |
| All | Every class | Food Buff; Main-Hand Oil or Stone; Off-Hand Oil or Stone |
| Paladin | Paladin | Blessing, Paladin Aura, Righteous Fury |
| Priest Group Buffs | Priest | Power Word: Fortitude, Divine Spirit, Shadow Protection |
| Priest Self | Priest | Inner Fire, Shadowform, Fear Ward |
| Hunter | Hunter | Aspect, Trueshot Aura, Pet, Ammo |
| Shaman Weapons | Shaman | Main-Hand Imbue, Off-Hand Imbue, Elemental Shield |
| Totems | Shaman | Each element's totem |
| Mage | Mage | Arcane Intellect, Armor, Dampen or Amplify Magic, Mana Gem |
| Warlock | Warlock | Demon Armor, Demon, Soulstone, Firestone or Spellstone, Healthstone |
| Druid | Druid | Mark of the Wild, Thorns, Omen of Clarity |
| Rogue Poisons | Rogue | Main-Hand Poison, Off-Hand Poison |

A preset fills only reminders the character can have; one already on another
bar stays there and the status line names it. A preset whose reminders are all
on bars already reads **All on Bars** and makes no bar. (Elixirs and Flasks has
no preset; add it with **+**.)

## Custom bars

`Modules/BuffReminders/Custom.lua` holds bars, placement, the editing API and the
list of reminders; the builder above is their editor. Without a custom bar the
module works as before. Bars are per profile, so they travel with profile
export and import; at most 8 bars with 12 reminders each.

- **One place per reminder**: a built-in reminder placed on a bar shows only
  there and leaves the main display (its icon, its group watcher row and its
  click button). Picking it in another bar's **+** list moves it there
  (`M:MoveEntryTo`). **Remove**, a bar that is off, a bar for other classes and
  **Delete Bar** give it back to the main display. Adding a built-in reminder
  that was switched off switches it on.
- **Per bar**: name, **Condition**, **When to Show**, **Classes**, Where,
  **Most Urgent Only** (`mode`: icons or single; Text stays a main-display
  option), on or off, look and member-tile look, and its own Edit Mode element
  (`positions["buffRemindersCustom:<id>"]`). **Hide While Mounted**, **Hide
  While Dead** and **While Resting** stay module-wide.
- **Drawing**: a bar draws its optional title, its icons, then a row of member
  tiles per group reminder (one tile per member, names in class color, dead
  members crossed out; custom group buffs skip offline members). Menus open
  from the bar's own edge in its own **Menus Open** direction.

How custom entries work (`M:CustomSpec`): they become reminder specs in the
same shape as the built-in ones, so reading, combat estimates, clicks and the
group watcher treat them alike.

- **Buff**: present when an aura with one of its spell IDs or the spell's name
  is on you (or on each member, or on anyone in the group), plus **Also
  Counts**. The click casts the highest rank you know: the saved spell, the ID
  `C_Spell.GetSpellIDForSpellIdentifier` returns for its name, and the highest
  spellbook entry with that name (`C_SpellBook.GetSpellBookItemInfo`), searched
  from the top as `M:Best` does. Hidden until learned; dimmed without mana.
- **Item**: present while the aura of its use spell (`C_Item.GetItemSpell`) is on
  you; the click uses the item; with none in your bags it does not show.
- **Weapon enhancement**: a temporary enchant on the chosen hand
  (`C_Item.GetWeaponEnchantInfo`, readable in combat); the click uses the item on
  that weapon slot (`target-slot` 16 or 17).
- Saved entries hold IDs, never names, so bars work in every client language.

Saved data, validated by `BuffRemindersData.InitializeCustom` and
`InitializeSlots` (invalid data is refused, never reset; an unknown built-in key
from a later version is kept and ignored):

```lua
custom = { nextId = 3, bars = {
  { id = 1, name = "Paladin", enabled = true, classes = { PALADIN = true },
    when = "needed", group = "group", mode = "icons",
    where = { world = true, dungeon = true, raid = true, battleground = true },
    look = { ... }, watchLook = { ... },         -- Bar Default keys + title; tile look
    entries = { { kind = "builtin", key = "blessing" },
      { kind = "buff", uid = 2, spell = 20217, check = "members", mine = true,
        classes = { WARRIOR = true }, also = { 25898 }, warn = 0 },
      { kind = "item", uid = 4, item = 13452, also = {}, warn = 0 },
      { kind = "weapon", uid = 5, item = 12643, hand = 1, warn = 0 } } } } }
-- Only values changed from the bar's: key = built-in key or "custom:<uid>".
slots = { arcaneIntellect = { glow = true, glowBelow = 60, warn = 2 },
  ["custom:2"] = { soundName = "kit:RAID_WARNING", when = "neededOOC", group = "raid" } }
mainOrder = { "armor", "arcaneIntellect" }    -- the main display's order
```

Bars and custom entries share one id counter that never goes back, so a new
bar never inherits a deleted bar's Edit Mode position. Deleting a bar or
removing a custom entry clears its slot settings.

Unknowns for custom bars (in-game checks B36–B47):

- Whether `GetSpellIDForSpellIdentifier` returns your highest rank for a name
  (the spellbook search covers it either way).
- Whether every consumable's aura is its use spell (**Also Counts** covers the
  exceptions).
- Whether several Paladins' blessings stack on one player on Forever (the
  Blessing reminder keeps its "only your own" rule).

## Builder plan checklist

Built on `feature/buff-reminders-builder`, one commit per stage:

- [x] Data: Bar Default look and the one-time switch, nine positions, colors,
  glow styles and times, sounds, slots and main order, presets without
  overlaps (class presets only for their class), Title Case names.
- [x] New reminders: Fear Ward, Omen of Clarity, Healthstone and Mana Gem
  (carried items), Ammo (Hunters on; Warriors and Rogues opt-in).
- [x] IconKit: whole-pixel borders and the four glows; the display draws the
  Bar Default look and per-icon Alerts.
- [x] Settings pages: folding sections with the sidebar's spinning plus and
  fading separator lines.
- [x] Builder pinned above the settings; Bar menu, Condition, Most Urgent
  Only, Bar On, Where, Zoom, Sample, + picker, drag to reorder.
- [x] Slot popout: Reminder, Application and Alerts.
- [x] Settings in three tabs: General (Bar, Reminders, Glow & Sound,
  Visibility, Group Watcher), Icon (Icons, Border), Text (Text, Time Text, Charge
  Text, State Text, Hand Labels); the look moved off the Layout card.
- [x] Mock tests (`tests/buff_reminders_builder.py` and the updated Buff
  Reminders tests); smoke test.
- [ ] In-game checks B48–B63 (needs the player).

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
  Each hand is read on its own (`Enum.WeaponSlot` MainHand / OffHand), as
  Blizzard's buff frame does.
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

`python tests/buff_reminders.py` (Mage timing/combat/resources/modes/page/
validation, Shaman totems and imbues, Paladin watcher and deaths, Warlock
Soulstone, group watcher look, retired Rogue Tools adoption and import, making
one: poison and oil crafts, Warlock stones, solo Soulstone; pickers in the slot
popout; oils and stones per hand: adoption, placement, own pick, shields and
two-handers, text merge), `python tests/buff_reminders_custom.py` (custom bars: validation,
presets, placement, custom buffs, items and weapon enhancements, member tiles
and class filters, per-bar When, Where and Show, click pools and frozen combat
layouts, Edit Mode cards, export and import, the builder: Bar menu, + picker,
popouts, bar settings), `python tests/buff_reminders_builder.py` (Bar Default
switch, slot settings and validation, main order, glow under a time left, text
positions and time colors, presets per class, Ammo, Healthstone, Mana Gem,
Fear Ward), `python tests/smoke.py`, the full suite and
`python tools/build_release.py`.

## In-game checks

| Check | Navigation | Action | Required state | Confirmation |
| --- | --- | --- | --- | --- |
| B1 Turn on | `/ptg` → sidebar **Buff Reminders** | Click the page header switch on | Out of combat; client restarted once after updating | Missing buffs for your class appear as icons below the middle of the screen; nothing from other classes |
| B2 Your class only | `/ptg` → sidebar **Buff Reminders** → builder **+** | Read the list | Out of combat | Only your class's reminders are listed under your class name, then **General**, e.g. Mage: Arcane Intellect, Armor, Dampen or Amplify Magic, Mana Gem |
| B3 Expiring | **General** tab → **Reminders** → **Warn Before Expiry** → **15 Min Before** | Cast a 30–60 minute self buff, e.g. Arcane Intellect | Out of combat | The icon shows a gold border, a time such as `14m` in its center and **Expiring** below it; it disappears once more than 15 minutes are left |
| B4 Combat estimate | (display on screen) | With an expiring reminder shown, pull a mob | Enter combat | The timer keeps counting with no mark in front; after combat it shows the exact time again |
| B5 Click to reapply | (display on screen) | Left-click a missing reminder icon | Out of combat, enough mana, **Reminders** → **Left-Click Reapplies** on | Your highest rank is cast on you and the icon disappears |
| B6 Click in combat | (display on screen) | As a Warrior, let Battle Shout run low before a pull; click its icon during combat | In combat | Battle Shout is cast; the icon stays in place, faded, until combat ends |
| B7 Dismiss | (display on screen) | Right-click a reminder; then `/reload` | Out of combat | The icon hides; it returns after the reload or a loading screen |
| B8 Resources | **General** tab → **Reminders** → **Can't Apply It** | As a Rogue with no poisons, try **Dim the Reminder** then **Hide the Reminder** | Out of combat | Dim: the poison icons are grey; Hide: they disappear. Running out of mana only ever dims |
| B9 Text | Builder **Bar** → **Buff Reminders**; **General** tab → **Bar** → **Show As** → **Text** | Remove both poisons (Rogue) | Out of combat | One line reads `Poison Missing (MH/OH)` |
| B10 Totems | Builder **+** → **Water Totem** (if not on the bar); click its icon → **Application** → **Mana Spring Totem**; **General** tab → **Reminders** → **Several Totems Missing** → **One Totems Missing Icon** | Stand without totems; click the display icon twice | Shaman, out of combat | One **Totems Missing** icon; each click drops the next missing totem; placed totems clear |
| B11 Group watcher | Layout display **Buff Reminders: Group** | Join a party as a Paladin (or Priest, Mage, Druid); click a member's icon | Out of combat | One icon per member with their name in class colour; the click blesses/buffs that player and the icon clears |
| B12 Soulstone | (display on screen) | As a Warlock in a party, target a healer and click **Soulstone**; then clear your target and click again (with a new stone) | Out of combat, Soulstone in bags | The stone goes on your target; with no target, on you. The icon shows who has it |
| B13 Bar look | `/ptg` → sidebar **Buff Reminders**, builder **Bar** → **Buff Reminders** | **Icon** tab → **Icons**: **Grow** → **Vertical Down**, **Width** 52; then **General** tab → **Bar** → **Use Bar Default** | Out of combat | Icons stack downward at the larger size in the preview and on screen; **Use Bar Default** returns them to the centered 40×32 row |
| B14 Rogue Tools retired | `/ptg` → sidebar | Look for **Rogue Tools**; open **Buff Reminders** → **Rogue Buffs** | Rogue, out of combat | No Rogue Tools page or Layout displays remain; Buff Reminders is on with your poison reminders and the same time and charge warnings Rogue Tools had |
| B16 Poison menu | (display on screen) | As a Rogue with two poison families in your bags, click the round arrow button at the **MH** icon's bottom-right corner; pick a different poison | Out of combat | A menu opens above the whole display (not over any icon) listing each poison with its count on the icon and a check beside the last used; hovering a row shows the poison's tooltip; the pick is applied and the next plain click on **MH** applies the same poison |
| B17 Remembered | (display on screen) | After B16, type `/reload`; log out and back in; check another character | Out of combat | The **MH** click still applies your pick after each; another character keeps its own |
| B18 Food menu | (display on screen) | With no food eaten yet, click the food icon; pick a food; later click the icon again | Out of combat, food in bags | First click opens the food menu with a note; the pick is eaten; the next click eats the same food |
| B19 Learn food | (display on screen), then the builder | Pick food A from the food icon's corner tab menu; eat a different food B straight from your bags; then click the food icon. In the builder, click the **Food Buff** icon → **Application** → **Food Icon Eats** → **Last Food Eaten**; click the food icon on screen again | Out of combat, both foods in bags | The first click eats A and A stays checked in the menu; after the setting change the icon shows and eats B |
| B20 Icon and text options | `/ptg` → sidebar **Buff Reminders** | **Icon** tab: Width 52, Height 30, **Border** → **Border Size** 2, change **Border Colors** → **Missing**; **Text** tab: pick a **Font**, **Outline** → **Thick**, **Time Text** → **Position** → **Top Left**; **Hand Labels** → **Label Text** → **Main Hand / Off Hand**; then **General** tab → **Bar** → **Use Bar Default** | Out of combat | Icons resize (art stays square), borders thicken and recolor, times change font and position, labels read Main Hand / Off Hand, in the preview and on screen; **Use Bar Default** restores everything |
| B21 Menus in combat | (display on screen) | Open a menu, then pull a mob | Enter combat | The menu and the corner tabs disappear at once; tabs return when combat ends |
| B22 Group watcher look | Window header **Layout** → click **Buff Reminders: Group** | In a party as a Paladin (or Priest, Mage, Druid): open **Icons**, set Width 40, Height 26, change **Missing**; open **Timer text**, set **Below icon** and **Thick**; open **Names**, set **Below icon** | Out of combat | Tiles resize (art stays square) and recolour; timers sit under each tile with the name under the timer; the main display is unchanged; **Reset** restores the group look |
| B23 Dismiss in combat | (display on screen, two or more reminders up) | Enter combat, then right-click the first reminder | In combat, **When Needed** (not OOC) | The icon hides at once; the others stay where they were; after combat it stays hidden until the next loading screen |
| B24 Food in bags | (display on screen) | Log in (or `/reload`) with food in your bags and no food buff; then click the food icon's corner tab. Then, without reloading, buy or loot a different food, and eat or sell the last of one | Out of combat | The food icon is not dimmed within a few seconds and the menu lists your foods, not drinks; the new food appears and the used-up one disappears within a second, with no reload. If it stays dimmed, run `/run for b=0,4 do for s=1,C_Container.GetContainerNumSlots(b) do local i=C_Container.GetContainerItemID(b,s) if i then local _,_,_,_,_,c,u=C_Item.GetItemInfoInstant(i) if c==0 then print(i,u,C_Item.GetItemSpell(i)) end end end end` and report the lines |
| B25 Carrot on a Stick | (display on screen) | With Carrot on a Stick in your bags, mount; click **Equip**; dismount; click **Remove**; mount again and enter combat | Out of combat for the clicks, then in combat | Mounted: only the carrot reminder shows and the click equips it; dismounted: **Remove** shows and the click puts your old trinket back; in combat the carrot reminder is gone and other icons don't move |
| B25b No carrot, no icon | (display on screen) | On a character with no Carrot on a Stick in their bags (bank it, or use one without), mount; then open **Layout** | Out of combat | No carrot reminder while mounted, and no carrot sample in Layout |
| B26 Menu look | (display on screen) | With the **Blizzard** interface theme, hover the round arrow button on an icon, click it, hover a row, then pick one | Out of combat | The button glows on hover, points toward the menu and looks pressed while it is open; the menu has the stock tooltip border, gold title, a check beside the last used, counts on the icons and the item's own tooltip on hover |
| B27 Poison warning units | `/ptg` → sidebar **Buff Reminders** → **General** tab → **Reminders** | Drag **Poison Warn Before Expiry** all the way left; then type 3 in its box and press Enter | Rogue, out of combat, **Time Reminder** on, a poison reminder on | The box reads 1, then 3, with **min** after it; **Poison Warn at Charges** shows **charges** after its box; a poison with under 3 minutes left now shows its warning |
| B28 Make a poison | (display on screen) | As a Rogue with no poison of the **MH** icon's family in your bags but its reagents (e.g. Dust of Decay and an Empty Vial for Instant Poison), hover the **MH** icon, then left-click it; then left-click it again | Out of combat, standing still, **Left-Click Makes One** on, recipe learned | The icon is not dimmed and its tooltip says "left-click to make <poison>"; the click opens the Poisons window, crafts one and closes the window when the cast ends; the second click puts the poison on your main hand. If the window stays open with a chat line "press Create…", report it |
| B29 Finished first | (display on screen) | With one finished poison of that family in your bags and the reagents too, left-click the **MH** icon | Out of combat | The poison is applied straight away; nothing is crafted and no window opens |
| B30 Make from the menu | (display on screen) | Click the round arrow button at the **OH** icon's bottom-right corner; look for the **Make one** group and click a row | Out of combat, reagents for a poison you have none of | The menu lists **Make <poison>** rows with how many you can make; clicking one crafts it and the next plain click on **OH** applies that poison |
| B31 Your window stays | Open the Poisons profession yourself (your usual Professions button or key) | Leave the window open and left-click a poison icon that will make one | Out of combat | The poison is crafted in the open window and the window stays open afterwards |
| B32 Create Firestone | Builder **+** → **Firestone or Spellstone** (**Turns It On**); click its icon → **Application** → **Stone to Use** → **Firestone** | Left-click the stone icon on screen; then left-click it again | Warlock, out of combat, no Firestone in bags, a Soul Shard, Create Firestone learned | The first click casts Create Firestone (highest rank you know); the second applies the stone to your weapon |
| B33 Soulstone solo | `/ptg` → sidebar **Buff Reminders** → **General** tab → **Reminders** → **Soulstone When Solo** | Turn it on while solo; left-click the Soulstone icon | Warlock, out of combat, a Soul Shard or a Soulstone | Off: no Soulstone reminder while solo. On: it shows (**Create Soulstone** with only a shard); the click creates one, the next click puts it on you (or your friendly target) |
| B34 Weapon oil | Builder **+** → **Main-Hand Oil or Stone** (**Turns It On**) | After using an oil once (so it's the last used), use up the rest; with its reagents in your bags, left-click the oil icon | Out of combat, Enchanting recipe learned | The Enchanting window opens, one oil is crafted and the window closes; the next click applies it |
| B35 Switched off | `/ptg` → sidebar **Buff Reminders** → **General** tab → **Reminders** → **Left-Click Makes One** off | Repeat B28 | Out of combat | Nothing is crafted; the poison icon is dimmed (or hidden with **Can't Apply It** → **Hide the Reminder**) and the click opens the poison menu |
| B36 New bar | `/ptg` → sidebar **Buff Reminders** → builder **Bar** → **New Empty Bar** | Pick **Paladin Aura** (or any of your class's reminders) in the list that opens | Out of combat, module on | **Bar** reads **New Bar 1** (the number counts your bars); the reminder sits in the preview; it is gone from the main display and shows on its own bar when due |
| B37 Move between bars | Builder **Bar** → **New Empty Bar**, then **+** | Click in the search box and type part of the reminder from B36; click its row (it reads **On New Bar 1 · Moves Here**) | Out of combat | The list stays open while you type; the click moves the reminder to the new bar, the status line reads "Moved <reminder> from New Bar 1 to New Bar 2.", and **New Bar 1** no longer has it |
| B38 Presets | Builder **Bar** → **From Preset** | Read the presets; pick **All**, then your class's preset | Out of combat | Only **All** and your class's presets are listed (one whose reminders are all on bars reads **All on Bars** and can't be picked); **All** holds Food Buff, Main-Hand Oil or Stone and Off-Hand Oil or Stone; the class preset holds the reminders in [Presets](#presets) that you have, with no reminder in two bars |
| B39 Custom buff | A custom bar selected in **Bar** → **+** → **Your Spells** (or **On You Now**) | Pick a buff spell; let it run out; click the icon on screen | Out of combat | The icon shows **Missing** with the spell's icon; the click casts your highest rank on you and the icon clears |
| B40 Group buff | Click the custom buff from B39 in the preview → **Application** → **Check** → **Each Group Member**; **Members to Check** → one class | Join a party with that class and another | Out of combat | Tiles appear under the bar only for members of the chosen class; clicking a tile buffs that player |
| B41 Item | A custom bar selected → **+** → **In Your Bags** | Pick an elixir or flask; drink one | Out of combat | Before: the icon shows **Missing**; after drinking it clears; with none left it dims (or hides with **Can't Apply It** → **Hide the Reminder**) |
| B42 Weapon stone | Click an item in the preview → **Application** → **Applies To** → **Off-Hand Weapon** | With a stone or oil in your bags and an off-hand weapon, click the icon on screen | Out of combat | The item is used on the off-hand weapon and the icon clears while the enchant lasts |
| B43 Drop and name | A custom bar selected in the builder | Drag a spell from the spellbook onto the **+**; then click **+**, type a spell name in the search box and press Enter | Out of combat | Both are added as custom buffs; on the main display the status line says spells and items go on custom bars |
| B44 Bar rules | A custom bar selected: **Where** dropdown, **General** tab → **Visibility** → **Classes**, **Condition** | In **Where**, click **Dungeons** (from **Everywhere**); then another class's chip; then **Condition** → **When Needed (OOC)** and pull a mob | Out of combat, then combat | The bar hides in the open world; with another class chosen it hides and its built-in reminders return to the main display; with OOC it hides in combat |
| B45 Edit Mode | A custom bar selected → **General** tab → **Bar** → **Move in Layout** | Drag the bar; back on the page change **Icon** tab → **Grow** and **Width** and **General** tab → **Bar** → **Show Bar Title**; then **Use Bar Default** | Out of combat | Only that bar moves and changes; the main display is unchanged; **Use Bar Default** puts that bar back on Bar Default |
| B46 Combat | (bars on screen) | With an expiring custom reminder up, pull a mob; click the icon | In combat | The bar's icons keep their places, the timer keeps counting with no mark in front, and the click still applies it |
| B47 Off and delete | A custom bar selected → **General** tab → **Bar** | Click **Turn Bar Off**; then **Turn Bar On**; then **Delete Bar** twice | Out of combat | Off: the bar hides and its built-in reminders show on the main display; on: back on the bar; the first **Delete Bar** click reads **Click Again to Delete**, the second deletes, returns the reminders and selects **Buff Reminders** |
| B48 Restart and Bar Default | Quit and restart the game; `/ptg` → sidebar **Buff Reminders** | Look at the page, then the reminders on screen | Client restarted after updating (new files), out of combat | The **Reminder Bars** builder sits at the top; scrolling the settings leaves it in place. On screen: 40×32 icons, a 1 px border, the time centered, **Missing** / **Expiring** under each icon within its width |
| B49 Fixed size | Builder | Switch **Bar** between **Buff Reminders** and a custom bar; click **1x**, **1.1x**, **1.2x**; change **Sample** | Out of combat | The builder keeps the same height throughout; a bar too wide for the preview shrinks to fit |
| B50 Vertical | **Icon** tab → **Grow** → **Vertical Centered** | Look at the builder | Out of combat | The head moves beside the preview at the same height; the preview shows a vertical bar |
| B51 Slot popout | Click an icon in the preview | Open **Reminder**, **Application** and **Alerts**; in **Alerts** set **Glow** → **Under 2 Min**; then **Use Bar Settings** | Out of combat | The popout opens under the preview, lined up with the icon and at normal size at any zoom; **Glow** gets a gold dot and **Reset**, the tab reads **Alerts · 2**; **Use Bar Settings** clears them; clicking outside closes the popout |
| B52 Glow styles | **General** tab → **Glow & Sound** → **Glow** → **Whenever Expiring**; **Glow Style** | With **Sample** → **Mixed States**, try **Border Pulse**, **PTG Glow**, **Pixel** and **Blizzard Proc** | Out of combat | Expiring icons glow in each style (pulsing edge, soft glow past the icon, running lines, proc loop); missing ones never glow; nothing glows with **Glow** → **Off** |
| B53 Crisp border | Global settings → UI scale | Change the UI scale twice; look at the reminder borders and the builder preview at **1x** | Out of combat | Each border stays one crisp, even pixel on all four sides |
| B54 Text places and colors | **Text** tab → **Time Text** → **Position**; **Fine Tune** | Try **Top Left**, **Bottom**, **Below Icon**; press > three times; set **Sample** → **Live Countdown** | Out of combat | The time moves to each place and 3 units right; times of 2 min or less are red, 5 min or less yellow, longer white |
| B55 Missing fits | **Icon** tab → **Width** 24; **Text** tab → **State Text** → **Size** 16, **Wider Than Icon** → **Fit the Icon** | Look at a missing reminder | Out of combat | **Missing** shrinks to stay inside the icon's width; with **Let It Overlap** it is full size and wider |
| B56 Sound | **General** tab → **Glow & Sound** → **Sound** → **Raid Warning** | Let a reminder appear (cancel a buff) | Out of combat | The raid warning sound plays once when it appears, not every update; **None** is silent |
| B57 Order | Builder, **Bar** → **Buff Reminders** | Drag the first icon past the second; `/reload` | Out of combat | A gold marker shows where it lands; the display on screen uses the new order, also after the reload |
| B58 Folding groups | `/ptg` → sidebar **Buff Reminders** | Click the plus beside **Icons**; click it again | Out of combat | The plus spins as the group folds; on opening, its rows fade in; faint lines under the headings fade out to the right |
| B59 New reminders | (display on screen) | Priest: learn Fear Ward and let it lapse. Druid: Omen of Clarity. Mage: learn Conjure Mana Agate, use your gem. Warlock: learn Create Healthstone, use your stone. Hunter: shoot until 200 or fewer arrows or bullets are left | Out of combat | Each shows when due: **Fear Ward** / **Omen of Clarity** missing; **Mana Gem** / **Healthstone** missing while none is in your bags (click conjures or creates one); **Ammo** shows the count and **Expiring** at 200 or fewer, **Missing** with none equipped |
| B60 Ammo needs a bow or gun | (display on screen), then builder **+** | As a Rogue or Warrior with no bow, crossbow or gun equipped, look for the ammo icon; pick **Ammo** in **+**; then equip a gun with bullets in your bags, then a bow with no arrows | Out of combat | No ammo icon without a ranged weapon that takes ammo, even after picking it; with the gun it tracks your bullets (bullet icon); with the bow and no arrows anywhere it shows nothing |
| B61 Builder in combat | Builder with a popout open | Pull a mob | Enter combat | The popout closes and the builder's controls are disabled until combat ends |
| B62 Search a reminder | Window header search | Type **arcane intellect** (or one of your reminders) and pick the Buff Reminders result | Out of combat | The page opens with that reminder's popout on **Application** (or says it is off and to add it with +) |
| B63 Settings tabs | `/ptg` → sidebar **Buff Reminders**, the tabs under the builder | Click **General**, **Icon**, **Text**; then search **font** in the window header and pick the Buff Reminders result | Out of combat | Each tab shows only its sections (General, selected first: Bar, Reminders, Glow & Sound, Visibility, Group Watcher; Icon: Icons, Border; Text: Text, Time Text, Charge Text, State Text, Hand Labels) and starts at the top; the search switches to **Text** and flashes **Font** |
| B64 Off hand shows | Builder **+** → **Off-Hand Oil or Stone** (**Turns It On**) | Equip two one-hand weapons | Out of combat, a sharpening stone in bags, nothing on the off hand | An icon labelled **OH** shows **Missing**; the main-hand icon is unaffected |
| B65 Off hand click | (display on screen) | Left-click the **OH** icon | Out of combat | The stone goes on the off-hand weapon; the **OH** icon hides, or shows its time once Expiring |
| B66 Off hand pick | (display on screen) | Click the **OH** icon's corner tab and pick a weightstone; later let it run out and left-click the **OH** icon | Out of combat, a mace in the off hand, a weightstone and a sharpening stone in bags | The weightstone goes on the off hand and is checked in its menu; the next click uses it again; the **MH** icon still applies the sharpening stone |
| B67 Not a weapon | (display on screen) | Equip a shield in the off hand; then a two-handed weapon | Out of combat, **Off-Hand Oil or Stone** on | The **OH** icon disappears both times; the **MH** icon stays |
| B68 Carry-over | `/ptg` → sidebar **Buff Reminders** → the builder | Load this version and look at the bar that holds **Main-Hand Oil or Stone** | **Weapon Oils and Stones** was on a custom bar with fewer than 12 reminders before the update | **Off-Hand Oil or Stone** is on, right after **Main-Hand Oil or Stone** on the same bar |
| B69 Oils as text | Builder **Bar** → **Buff Reminders**; **General** tab → **Bar** → **Show As** → **Text** | Let both hands' stones run out | Two one-hand weapons, a stone in bags, both oil reminders on the main display | One line reads `Oil Missing (MH/OH)` |
| B15 Food aura | (display on screen) | Eat a Forever food; if the Food buff reminder stays, run `/run for i=1,40 do local a=C_UnitAuras.GetAuraDataByIndex("player",i,"HELPFUL") if not a then break end print(a.name,a.spellId) end` | Out of combat | The reminder clears once fed; otherwise report the printed food aura name and ID |

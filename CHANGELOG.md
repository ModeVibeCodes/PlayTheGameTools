# Play The Game Tools changelog

Global Settings now groups Appearance, account-wide Profiles, Optimizations and Class Colors. Bundled LibSharedMedia plus licensed PTG media populate the dropdowns. Standard game UI fonts inherit; module overrides stay in their own controls. Added account-wide profile selection/import/export, Auto Loot/Fast Loot, camera zoom, detected UI scale and red-error suppression. Prior page-only native feedback is retained; these additions await in-game confirmation. See docs/GLOBAL_SETTINGS.md.

## Unreleased

- **Combat Timer appearance.** The Combat Timer page has its own look again,
  in **General**, **Text** and **Frame** tabs under the preview: time format
  (with tenths, hours or plain seconds), brackets and a label, font, size,
  outline, alignment, text and shadow colors, an out-of-combat color and text,
  keeping the last time on screen after a fight, background texture and color,
  border style and color, a fixed size and the frame layer. **Out of Combat
  Sample** previews the out-of-combat look; **Reset Appearance** returns to the
  original. The Edit Mode Style card works as before, on top.
- **Threat Meter appearance and warnings.** The Threat Meter page now has a
  preview with sample situations and **General**, **Meter**, **Meter Text**,
  **Frame**, **Warning** and **Warning Text** tabs: rows and order, header,
  width, bar texture, height, spacing and colors (class, by threat or one
  color), fonts and sizes, what the value shows, theme or custom colors,
  background and border, and the warning threshold and color. New: an optional
  warning sound and a soft glow from the screen's edges with a cooldown, or
  **Threat Windows** (up to four, each flashing its own color as your threat
  climbs into it); **Hide When Solo** and **Hide Without Threat**. Two new
  displays, each with its own place in Edit Mode: **Warning Text** ("You pull
  at 130%", or how much threat is left) and **Threat Rank** ("Rank 2 of 5"),
  red close to pulling, yellow in the top ranks and green (or hidden)
  otherwise. **General** → **Displays** turns the meter, Warning Text, Threat
  Rank and the screen flash on or off one by one; Edit Mode shows all of them
  to place, even while off, with a sample at their real size. The page's
  preview is compact (three bars at most) and shows the two texts on the
  **Warning Text** tab.

- **Chat messages for automation.** Automation now says what it did, in one
  teal line starting "PTG -": **Auto Repaired** with the cost, **Auto Sold**
  junk items with what they sold for, **Picked up (quest)** and **Turned in
  (quest)** with the XP and money gained. Each line appears only once the game
  confirms the result, and only for actions the addon took for you.
- **Login message.** Logging in or reloading prints "Play The Game Tools -"
  with the version and how to open the settings (/PTG or the Escape menu
  button). "Please Update Addon for New Updates" appears when another Play The
  Game Tools user in your guild or group has a newer version (heard in the last
  14 days); addons cannot check CurseForge themselves.

## 0.5.0

- **Settings load only when you open them.** The settings window is now its own
  addon, **PTG Options**, in the same download: install both
  folders (`PlayTheGameTools` and `PlayTheGameTools_Options`). It loads the first
  time you type `/ptg`, use the Game Menu button or enter Edit Mode, so it no
  longer takes memory or load time during play. Your settings are unchanged.
- **Settings and combat.** `/ptg` during combat opens settings when combat
  ends, and settings close when combat starts.
- **`/ptg` is the only command.** `/ptgr` is gone; open the Guild window with
  **Open Guild** on its settings page or from the Quick Action Keyring.
- **Addon icon.** Play The Game Tools and PTG Options show the guild logo in
  the AddOns list instead of a question mark.
- **Smaller download.** Unused textures, fonts and code were removed (the
  package is about half its former size).
- **Buff Reminders: reminder bar builder.** The Buff Reminders page opens
  with **Reminders Preview**: a live preview of the bar you pick, pinned above the
  settings. Pick a bar or make one (**New Empty Bar**, **From Preset**) in
  **Bar**; set **Show Condition**, **Most Urgent Only**, **Bar On** and where it
  shows beside it. **+** adds any reminder (your class's, general ones, buffs on
  you, your spells, items in your bags), or drop a spell or item on it; drag
  icons to reorder. Click an icon to give it its own warning time, Show
  Condition, When to Show, what it casts, glow, sound and which texts show;
  everything else follows the bar. A reminder lives on one bar; picking it
  from another bar's list moves it there. Custom bars
  have their own name, classes, look and Edit Mode position, and travel with
  profile export. Presets never overlap and only show for your class.
- **Buff Reminders: new look.** Bar Default: 40×32 icons, a crisp 1 px border,
  the time centered and red at 2 minutes or less, yellow at 5 or less;
  charges top right; **Missing** / **Expiring** under the icon. Every text has
  nine positions, Fine Tune and its own color; borders can use SharedMedia;
  four glows (Border Pulse, PTG Glow, Pixel, Blizzard Proc) and sounds, off by
  default. Settings sit in three tabs, **General**, **Icon** and **Text**, in
  sections that fold with the sidebar's spinning plus.
- **Settings pages**: the group name above each page title is gone (the
  sidebar shows it), so pages start higher. Slider fills now end at the
  thumb instead of short of it.
- **Buff Reminders: new reminders.** Fear Ward (Priest), Omen of Clarity
  (Druid), Mana Gem (Mage) and Healthstone (Warlock) while none is carried,
  and Ammo for Hunters at 200 or fewer (Warriors and Rogues can add it), only
  with a bow, crossbow or gun and its arrows or bullets equipped or in bags.
  Restart the client after updating. See docs/BUFF_REMINDERS.md.
- **Buff Reminders**: timers in combat no longer show a `~`; they keep counting
  from the last read before combat, as before.
- **Automation**: **Auto Sell Junk** and **Auto Repair** work again. They
  waited for the merchant window before it had opened, then gave up for the
  whole visit. **Auto Accept Quests** now accepts gossip quests and goes on past
  the quest text to accept them. **Auto Turn-In Quests** now runs the
  Continue and reward pages for quests that ask you to hand in items, and for
  delivery quests. Quests with several rewards to choose from, or that cost
  money, still wait for you.
- **Settings window regrouped.** The sidebar groups modules under Combat,
  Buffs & Reminders, Questing & Leveling, Professions and Utility. Each group
  has a drawn icon and its name flush left, with its modules indented below on
  faint branch lines. Each module ends in a gem socket: empty when off, set when
  on. The open page lights its name and the line from its group icon. A faint
  plus folds a group; a group's name shows only that group. Home sits at the top
  and Settings (a gear) at the bottom. Search moved to the window header, and
  the header button is **Edit Mode** again. See docs/SETTINGS_SIDEBAR.md.
- **Sidebar**: opening another module in the same group no longer redraws the
  gold line from the group icon. The old branch pulls back and the line runs
  up or down from where it was to the new module.
- **Home**: What's new, your modules, your guild (name, rank, online, message
  of the day), your profile and About. The window opens on Home after an addon
  update; otherwise it reopens on the page you last used, also after a reload.
- **Optimizations** (Utility): Fast loot, Hide red error text and Camera
  distance moved here from Settings > Game, with your values. It is on by
  default; off pauses all three without changing them.
- **Chat shortcuts** (Optimizations): `/rl` reloads the interface and `/kb`
  opens Quick Keybind Mode. Each has its own switch and is off until you turn
  it on; Optimizations off pauses them too. `/kb` does nothing in combat and
  says so. Another addon's `/rl` or `/kb` may answer instead.
- **Settings**: Theme offers Blizzard and Modern (the mode theme is retired; a
  profile on it opens in Blizzard). **Font** and **Texture** are back as
  defaults for every display without its own choice (applied after a reload).
  A new **Animations** switch turns off the window's small animations. About
  moved to Home; the Map Labels notice is under Credits.

- **Dungeon Loot is removed.** Its page, window, map pins, Quick Action
  Keyring icon and the Open Dungeon Loot key binding are gone. Each profile's
  Dungeon Loot settings are cleared when it is next loaded, its icon leaves
  your keyrings (other icons keep their order) and a key you had bound to Open
  Dungeon Loot is unbound at login, with one chat line naming the key. Other modules are unchanged. Restart the game
  client after updating; `/reload` is not enough.

- **Buff Reminders**: food in your bags is found again. Forever's Well Fed
  foods use the **Nutritious Food** spell, which the food check didn't know, so
  they were found only by the "eating" line in their tooltip. When that tooltip
  was read before its text had loaded, the food counted as not food until a
  `/reload`. Nutritious Food is now known by ID and name, and an early tooltip
  read is checked again a few seconds later. See docs/BUFF_REMINDERS.md.
- **Trinket Swap**: a swap from the menu now plays the trinket's own pick-up
  and put-down sounds, as a swap on the character sheet does (it goes through
  the cursor the same way). See docs/TRINKET_SWAP.md.
- **Quick Action Keyring (revision 2)**: renamed from Quick Actions; the Guild
  icon shows your guild's crest. New Obsidian look by default: steel 1 px
  borders, a segmented connector and no backdrop (Style presets and eight
  connectors in five colours). Keyrings on the keyring: Professions become one
  slot that fans out on hover (or click, or replaces the ring with a Back
  button), and players build up to 8 keyrings of their own with spells, items,
  macros, mounts and toys dropped onto a visual keyring editor, plus other
  addons' minimap buttons (LibDataBroker launchers and Addon Compartment
  entries) from the + picker's Addons tab. The settings
  page is condensed (details in two collapsed sections) with a Preview Keyring
  header button. Revision 1 order and hidden choices are adopted once.
- **Quick Actions redesign**: the launcher and its ring get solid borders
  with a soft hover glow instead of dotted edges, sharp pixel-snapped icons,
  a real dice icon for Dungeon Loot, a key ring launcher, names on hover, a
  dot on the icon whose window is open and a soft open/close animation.
  Quick Actions now has its own page (on by default): show, hide and order
  every icon, a keybind (toggle or hold, with number keys 1-9 while open),
  Escape and click-elsewhere closing, an optional "Open During Combat", the
  ring shape (fans away from screen edges, full ring or storage drawer) and
  every look and animation choice. One ring icon size replaces the separate
  Class Training and Dungeon Loot sizes (a changed size is adopted once; the
  old saved values are kept). Right-click the launcher for its settings. See
  docs/QUICK_ACTIONS.md.
- **Experience Bar**: the session clock and XP/hr now survive `/reload` and
  a logout of up to 30 minutes (time logged out is not counted); longer breaks
  start a new session. New first session line, **Show time this level**: your
  class icon and time played at this level, from `/played`, saved per
  character and restarted on level-up. The session line now reads
  `Session: 00:42:10 - 6000 XP/hr`. See docs/ENHANCED_EXPERIENCE_BAR.md.
- **Experience Bar → Bar Look**: new **Blizzard** choice that draws Forever's
  own experience bar art (frame, 20 segments, rested marker, status bar text)
  at Blizzard's height. **Play The Game** stays the default and is unchanged.
- **Experience Bar → Customize Bar** (Layout Style card): width, height,
  texture, colours and, for the bar text, session text and time this level
  each, position (inside, above or below; left, centre or right), X/Y offset,
  font, size, outline, colour and opacity. New defaults: bar text inside at
  the left, session under the bar at the left, time this level on the same
  line at the right. Reset on the card restores them. The Blizzard look has
  its own **Height** (Blizzard's 17 px by default); taller, its art and bar
  grow with it.
- **Buff Reminders** (new, off by default): warns when your class buffs,
  poisons, imbues, totems, group buffs or food are missing or about to run
  out, for your class only. Timers are read out of combat and keep counting
  through combat (shown with `~`). Reminders dim or hide when you can't apply
  them, show as icons, text or the most urgent one, and reapply with a
  left-click (buffs for others go on your friendly target, else you). The
  group watcher shows your buff on every party or raid member with their name
  in class colour. Shamans pick which totems to be reminded about. Styling
  lives on two Layout Style cards. See docs/BUFF_REMINDERS.md.
- **Rogue Tools is retired**: Buff Reminders covers its Poison Reminder and
  Quick Poisons. A profile with Rogue Tools on turns Buff Reminders on once,
  with the same time, charge, When and right-click settings; Rogue Tools'
  saved settings are kept, unread, and old exported profiles still import.
- Buff Reminders revision: click applies what you used last; a gold corner
  tab opens a menu of every choice (poisons per hand, food, imbues, oils,
  stones, blessing, aura, aspect, armor, demon, totems), opening outside the
  display. Item picks are remembered per character across reloads and
  logouts. New Style card groups: Icons (width, height, 1 px default border,
  colours), Timer text (font, size, outline, position, colour) and Hand
  labels (MH / OH or Main Hand / Off Hand). No background by default; icons
  always share one line.
- Buff Reminders group watcher card now matches the main card: Icons (width,
  height, spacing, border size and colours) and Timer text (font, size,
  outline, position, colour), plus its own Names group.
- Buff Reminders: Carrot on a Stick reminder (General, only if you own one):
  Equip when mounted, Remove when not, never in combat; the click swaps
  trinkets and remembers what the carrot replaced, per character. It shows
  through Hide While Mounted. Combat now holds the layout the click buttons
  were placed for, even if a draw lands before PLAYER_REGEN_DISABLED.
- Buff Reminders choice menus under the Blizzard theme use stock art: a round
  arrow button on the icon (points where the menu opens, pressed while open)
  and a tooltip-style menu with gold titles, a check beside the last used,
  counts on the icons and each item's or spell's tooltip on hover.
- Carrot on a Stick reminder only shows while the carrot is worn or in your
  carried bags (the addon's own bag read; bank copies never count), and the
  Layout preview shows no carrot sample without one.
- Buff Reminders: the Rogue **Poison time warning** now goes down to 1 minute
  (was 5), and the poison warning sliders show their unit (min, charges)
  after the number box.
- Layout's Style card can carry extra groups for a display; Reset restores
  them too.
- **Buff Reminders: make one**: with none of a reminder's item in your bags,
  left-click makes one. Rogue poisons, weapon oils and sharpening stones are
  crafted from your reagents (the profession window opens, one is made and it
  closes again); Warlocks cast Create Firestone or Create Spellstone.
  Finished items are always used first. Choice menus get a **Make one** group.
  New **Left-click makes one** setting (on) and, for Warlocks, **Soulstone
  when solo** (off). Recipes seen in an open profession window are remembered
  per character in `PTGToolsDB.buffReminderRecipes`. See docs/BUFF_REMINDERS.md.

## 0.4.1

- Layout: dragging a Style card slider (Scale, Opacity, Text size, X/Y
  Offset) no longer makes the card shake or slide away. The card stays put
  while the slider is held and settles beside the display on release.
- Settings: the sidebar is 20px wider, so the **Play The Game Tools** title
  beside the logo no longer runs into its edge.

## 0.4.0

- v2 styles displays only in **Layout**. Each display's old font, color and
  size settings (Combat Timer, Profession & Food Bars, Experience Bar, Rogue
  Tools reminder and Quick Access, Campfire icon, Camp Buffs and Camp
  Contributions) are reset to their defaults once per profile, and those
  hidden settings are gone from the pages. Positions, Layout Style card values,
  module switches and show/hide options are kept. If anything was reset, one
  chat line and a banner in the settings window say so; **Dismiss** hides the
  banner for good. New or unchanged profiles show nothing.
- Switches that only turned information on or off came back as plain rows:
  Experience Bar **Show XP percent**, **Show XP amounts**, **Show rested XP**,
  **Show quest log XP**, **Rested overlay**, **Quest log overlay**, **Show
  session progress** and **Show XP per hour**; **Show Profession Names** and
  **Show Food Names**; and Rogue Tools' new **Poison Reminder** and **Quick
  Poisons** groups with **Show reminder**, **When**, **Show quick poisons**,
  **Menu opens** and the label, name, time, count and tooltip switches.
- Searching "rogue" no longer lists empty "Rogue Tools > Display >" results,
  and the Guild page's **Open Guild** result now outlines the page header's
  **Open Guild** button.
- Gameplay Enhancements is now two modules with their own switches: Campfire
  Monitor and Loot Sparkles. Each starts on only if Gameplay Enhancements and
  its own Enable switch were both on. The Enable Loot Sparkles and Enable
  Campfire Monitor switches are gone; the page switch is the switch. Campfire
  settings, positions and styles carry over, and searching "gameplay
  enhancements", "campfire" or "camp contributions" finds the right page.
- Map Labels' services and Loot Sparkles' "Sparkle On" targets are now a row of
  chips you click on and off. The Map Labels page shows one source line with a
  **Full notice in About** button; the full notice is unchanged in Settings →
  About.
- Guild Roster and Guild Recruitment are now one module, **Guild**: one
  sidebar entry and one switch. **Open Guild** in the page header (or the Guild
  icon in Quick Actions) opens one Guild window with **Roster** and **Recruit**
  tabs. Roster holds Class Summary, Members by Class with its search and
  filters, and the breakdowns in one scrolling column. Recruit keeps Level
  range, Levels per search, the class picks and the whisper box beside the
  results they change; the three clear/reset buttons are now one **History**
  menu there. `/ptgr` opens the window on Recruit. Guild is on after the
  update if either old module was on, and your recruit history, statistics,
  whisper text and level/class picks are kept. Searching "roster" or
  "recruitment" finds Guild.
- Dungeon Loot and Class Training browsers have their own windows. The page
  header's **Open Dungeon Loot** and **Open Class Training** buttons (usable while
  the module is on) open them; the Quick Actions Dungeon Loot icon and its
  keybinding open the Dungeon Loot window too, and the level-up popup's
  Training button opens Class Training on Available & Known. Each window moves
  freely, remembers its place for the session, closes with Escape, follows the
  Interface Theme and can be opened in combat; **Settings** returns to the
  module's page. The settings pages keep only settings: Dungeon Loot's former
  General tab (Quick Icon, Keybinding, Dungeon Data) is its page, and Class
  Training's ability lists left its page. No saved settings change.

- Threat Meter: your row's marker now sits in its own gap left of your bar, so
  it no longer blends into your class color. When you are close to pulling
  aggro the marker turns red (it was amber, which matched the Blizzard theme's
  gold marker) and a thin red frame surrounds your bar.

## 0.3.0

- Windows and pop-ups no longer stack: opening Settings, Edit Mode, the
  Recruiter or the Class Training flyout closes whichever of those is open.
  Companions stay with their window (Settings' pop-out preview and popup
  preview, the Recruiter's copy box). Escape now closes the addon's newest open
  window, dialog or dropdown first, one per press, before the game menu opens.
  The level-up popup and the reload prompt still appear on their own without
  closing anything.

- City Labels is now called Points of Interest Labels and uses icons instead of
  dots (Icon Size replaces Dot Size).
  Class Trainers and Profession Trainers each choose Mine (your class / your
  learned professions, detected automatically), All or Off; Mine is the default.
  Trainers and services Efficient Games has not recorded yet, such as the
  Undercity alchemy trainer, now come from CMaNGOS classic-db (GPL-3.0) Classic
  spawn positions (marked in the tooltip); see THIRD_PARTY_NOTICES.md.

## 0.2.0-beta.3

- Added City Labels (Quality of Life, off by default): colored dots with optional
  names on the world map for class and profession trainers, weapon masters,
  banks, auction houses, inns, flight masters, guild masters and transmogrifiers,
  plus opt-in stable masters, mailboxes, repair and other vendors. Your class's
  trainers and your faction by default; All Classes, Other Faction, Show Names,
  Dot Size and Name Size options. Hover a dot for the NPCs there. Locations are
  Data from Efficient Games (https://efficient.games), CC BY 4.0, condensed for
  the map; see THIRD_PARTY_NOTICES.md.
- Credits now read Mode and Prox.
- Display styling moved into Edit Mode. Selecting a display (click it, or pick
  it under Element) now shows its Text and Appearance settings in a styling
  column on the right of the Edit Mode panel: Combat Timer, Profession Bar, Food
  Bar, XP Bar (XP Bar / Session Text tabs), Rogue Poison Reminder and Quick
  Poisons (Quick Icon / Expanded Menu tabs), and the Campfire Icon, Camp Buffs
  and Contributions windows. These are the same controls and saved settings as
  before; settings pages now show only Options for these displays, and settings
  search no longer lists them. Rogue's Customize buttons open the display in
  Edit Mode. Loot Sparkles, Class Training and Dungeon Loot have no Edit Mode
  display, so their appearance settings stay on their pages. Hide at Maximum
  Level (XP Bar) is behavior and stays in settings.
- Declutter and unify the interface. Edit Mode is now the only place to move
  displays: one standard panel (Element, Anchor To, Attach, X/Y Offset, Reset
  Position, Settings, Exit) works for every display. Quick Access, Food Bar and
  Threat Meter now use the same Position Manager as the rest (their saved x/y
  seed the managed position once and keep mirroring screen offsets). Settings
  pages no longer have Position/Lock/offset rows, Campfire's separate Move
  Windows mode is gone, and saved Lock flags are kept but no longer read:
  displays move only in Edit Mode. The header Edit Mode button starts on the
  current page's display.
- One layout for every theme: Modern, Blizzard and mode share the sidebar,
  header (search, Profile, Edit Mode), pill/sub-tab pages and selection
  underline; themes differ only in colors, borders and textures.
- Removed redundant text and settings: long footer notes (How It Works,
  Visibility Help, Food Selection, Forecasts, Session Scope, Other Addon Suites,
  Campfire TLDRs, Rogue notes), generic panel sentences, Global Settings status
  rows, duplicate Enabled/Disabled text on the Dashboard, the XP Bar's in-page
  enable switch and Use PTG/Existing buttons (a saved "existing" choice becomes a
  disabled module, which looks the same). Automation warnings show only while an
  action is actually blocked.
- Performance: settings changes refresh only the visible page; Threat Meter
  polls only while it shows a target, from a separate driver frame; the XP
  session clock ticks only while session text is shown.
- Native in-game confirmation is pending; test with `/reload` out of combat.

## 0.2.0-beta.2 — first CurseForge release

- Tagged releases (`v<version>`) now publish automatically to CurseForge and
  GitHub Releases through BigWigsMods/packager, after the release builder
  guards and all tests pass. See docs/RELEASING.md. No addon behavior changed.

- Guild Tools -> Roster now has Members and Analytics tabs. Members adds a search
  box (name, class, race, zone, rank, notes, or a level such as 60 or 40-59),
  Class and Status filters, levels beside names, an online marker and a hover
  tooltip with rank, zone or last online, and notes. Analytics keeps the Class
  Summary and adds Online Now plus bar breakdowns by level, rank, race, last
  online and zone. Still read-only and session-only; native validation is pending.

- Rogue Quick Access Poisons now always supports right-click dismissal and has a
  Settings -> Dismiss Quick Access button, independent of the Reminder toggle. Hides the launcher/menu until Restore Dismissed
  or reload; Preview/Edit Mode still reveals it. Left-click applications unchanged.

- Owner accepted the final module layout and requested PR #26's merge to main.
  Keep all new layout/material behavior native to Mode; Modern and Blizzard
  retain their existing layouts. This acceptance does not expand gameplay/API
  validation. Current main's independent Blizzard border repair is preserved.

- Correct the description scope: retain category subheadings, panel summaries and
  minor labels in their original positions. Move the long explanatory blocks,
  including Quest Automation and Merchant Automation, to Mode page bottoms.
  Active automation rejection warnings return inline until cleared. Preserve
  all settings and original-theme layouts.

- Move optional Mode panel summaries and general explanatory notes to full-width
  page footers. Short pages place them at the bottom; long/wrapped notes scroll
  after controls without overlap. Keep live status and essential operational
  instructions inline. Preserve all note text, settings, search and other themes.

- Standardize Mode primary pills at 128×32 and center their group across module
  pages instead of stretching short rows into long ovals. Narrow rows scale all
  capsules proportionally. Give section viewports vertical clearance and remove
  redundant baselines touching the borders; tucked secondary tabs are unchanged.

- Fix Mode primary pills collapsing into one-pixel, unusable targets when their
  anchored viewport has not resolved its width. Wait for a usable viewport,
  relayout on the viewport's own size/show events, and retain safe widths for
  other Mode pill bars. Settings and module behavior are unchanged; `/reload` OOC.

- After owner approval of Campfire Monitor, extend the compact layout across
  Forever module settings in Mode only: fitted bordered pills, tucked sub-tabs,
  consistent Options/Text/Appearance/Position placement, picker-only colors,
  paired size/color rows and responsive left checkbox columns. Preserve every
  setting, feature gate, dynamic data view and callback. Keep Modern/Blizzard
  layouts unchanged. Broad native validation is pending; see
  docs/MODE_MODULE_LAYOUTS.md for the page map and exact checks.

- Pilot a unified Campfire Monitor settings layout in Mode: rounded element tabs,
  consistent Options/Text/Appearance/Position panels, paired size/color and
  opacity/color rows, responsive actions and search-aware navigation. Retain all
  settings and callbacks; Modern/Blizzard and gameplay behavior are unchanged.
  The background pass received positive owner feedback; this pilot awaits native review.
  Refinement: border the main pills, combine General's Options/Text, replace
  secondary pills with raised/tucked separator tabs, simplify muted descriptions,
  and slightly enlarge left headings. All settings/callbacks remain.
  Follow-up: replace low-resolution pill art with a dedicated smooth capsule,
  align General headers left, use underlined 20-unit headings and picker-only
  color rows. On wide mixed panels put toggles below the left header, keep sliders
  right and move the muted description inline. Search and all settings remain.
  Alignment pass: consistent text-centered thin header rules fading at both ends,
  a slightly larger separator with tighter spacing, truly clipped tucked tabs,
  and one centered row of equally resized main pills constrained to page width.

- Start the next Mode page-refinement experiment: darken only the page area from
  #303030 to #2A2A2A and overlay faint Figma-generated abstract planes/grain at
  18% opacity over the existing Figma material. Other themes, sidebar/control
  colors, module behavior and global-texture isolation are preserved. Native
  visual review is pending; use Reload OOC first.
- Fix the Blizzard theme's settings window and popups losing their stock dialog
  and tooltip borders: Global Border no longer replaces configuration edges and
  applies to module displays only. The saved selection is preserved. Reload OOC.

- Owner accepted the current mode cosmetic refresh and Global Texture isolation,
  and authorized PR #24's merge into main on 2026-11-09. Future interface changes
  will use a new PR; this acceptance does not expand module/gameplay validation.

- Fix Global Texture leaking into configuration backgrounds: restore mode's
  original graphite/sheen and keep Modern/Blizzard configuration materials
  independent of the global display-texture selection. Modules still inherit
  Global Texture; the saved selection is preserved. Apply with Reload OOC.

- Add opt-in **mode** interface theme under Global Settings → Appearance:
  neutral graphite Figma satin/soft-corner textures, licensed Lato typography,
  gray headings, cyan text-only hover and etched selection lines. Expanded,
  collapsible text categories have less-indented dot-prefixed children. Header
  search and active-profile shortcut reuse existing controls/pages. Existing themes,
  module controls and gameplay behavior are preserved. Apply with Reload OOC;
  new asset discovery may need a restart only if reload falls back. Native review
  pending. See docs/MODE_INTERFACE_THEME.md.
  Refinement: PTG logo/short title, 208-unit sidebar, padded module rows, darker
  descriptors, text-aligned right-fading underlines, rounded checkboxes/buttons,
  capsule on/off tracks with circular thumbs, thin scroll indicator and beveled
  separators. Remove header/navigation divider lines; place Profile far right
  and accent only its name. Prior appearance received positive owner feedback;
  these final native refinements still need review.
  Screenshot correction: replace 24px checkbox runtime files with 32px images;
  draw small controls without slices so their rounded silhouettes remain intact.
  Fit subcategories on one line using a wider navigation area and measured text.
  Restore Close far right with Profile next to it; make PTG Tools cyan. Native
  verification of this correction remains pending.
  Follow-up: remove mode window/page perimeter outlines, inset checked fills,
  align search with page titles, and center/size the profile text group. Center
  numeric values and round the existing-size slider thumb. Existing editing,
  navigation, module logic and other themes remain unchanged; native review pending.
  Fill-containment correction: use a solid rounded outer backing for mode toggles
  and checkboxes, with the same inset interior in both states and a distinct gray
  rim when checked. All regions share one frame; no new assets or state changes.
  Native confirmation is pending after reload.
  Owner reports improved containment; reduce mode switch/checkbox rims from two
  units to one and use charcoal #2B2B2B in both states. Native fit review pending.

- Owner accepted Global Settings and authorized PR #23's public main merge on
  2026-11-09; broader native coverage remains documented in GLOBAL_SETTINGS.md.

- Move Interface Theme from Dashboard to Global Settings → Appearance below the
  media options; remove the SharedMedia status text while keeping integration.

- Activate installed SharedMedia/MyMedia on first adoption, respecting later
  manual disables; consume its additional/custom media.
  Media dropdown labels now show names without parenthetical annotations.
- Remember shared font/texture/border registrations across reloads and discover
  cataloged assets from installed disabled providers without loading their code.
  Added a read-only local media indexer; current catalog contains 55 paths.
- Global Settings: removed the Shared Media, Loot and Errors, and Camera Distance
  descriptions; inset the Class Colors grid below its separator; discover optional
  installed Expressway fonts through LibSharedMedia without bundling their files.
- Added Guild Tools -> Roster: an opt-in page that lists every guild member under
  their class and totals each class in a Class Summary. Read-only; nothing about
  the roster is saved. Native validation is pending.

- Added a Recruiter icon to the Quick Actions ring. It appears while Recruitment
  is enabled, opens or closes the Recruiter window, and lights the main button
  while the window is open. Native validation is pending.

- Rogue Icon Gap now sets actual Main Hand/Off Hand separation. Removed individual
  image-padding controls and the Reminder's hidden cell-width spacing. Hand labels
  wrap with measured heights. Quick Access and its expanded menu start borderless;
  stock borders migrate once while custom border controls/settings remain.

- Rogue reminders support independent time and charge triggers. Charge Threshold
  ranges from 5 to 25 (default 10); either enabled threshold reveals the hand icon
  and Quick Access. Optional poison-charge text is distinct from bag counts.
  Unavailable charge data leaves timer reminders intact; native charge validation
  is pending.

- Removed the duplicate Rogue header icon. The left sidebar subcategory and
  compact top tab carry the class icon; tab On/Off sits close to the Rogue label.

- Rogue Display now exposes icon size, padding, reminder spacing and per-icon
  borders directly. Both elements have independent icon border colors/opacity,
  image opacity and optional icon backgrounds; window styling remains separate.
  Minimal keeps the reminder bare. Icon geometry/settings mocks pass; native
  visual review remains pending.

- Merged the Class Training and Dungeon Loot icons into one Quick Actions button.
  Clicking it opens the icons on a gold ring around it, and the button lights up
  while open; clicking an icon closes the ring. Only the button moves, through Edit Mode. It starts where the Class
  Training icon was; older icon positions and the Dungeon Loot lock preference
  stay in saved settings unused. The Lock Shortcut Icon control is removed.

- Refined Class Tools -> Rogue into Display, Settings and Position. Poison
  Reminder defaults to bare icons/hand text and supports per-hand right-click
  dismissal; Quick Access Poisons gains independent labels and shared Edit Mode.
  Added a Recent/poison-family availability grid, compact appearance editors and
  class-icon navigation/header. Existing customized styles/history are retained;
  new layout and dismissal native checks are pending.

- Added Class Tools -> Rogue: per-hand poison reminders and inventory-backed OOC
  item applications; Last Used Poison tracking and Poison Refresh Quick Apply
  selection; threshold-only Poisons profession icon with Always Show option;
  independent watcher/icon/menu appearance, layout, position and preview controls.
  First button candidate was owner-reported inert; revised item dispatch is
  owner-confirmed working in quick testing. Broader native coverage remains
  bounded by docs/FOREVER_ROGUE_POISONS.md.

- Edit Mode's Exit / Save button is now Exit, since positions are written as they
  change. Exit keeps a typed coordinate that was not applied yet and can no longer
  be stranded by a module error. Combat ends Edit Mode without reopening settings.
  Target, placement and Reset Offset no longer wipe offsets or custom attachment
  points, and UI anchors no longer require `issecretvalue` to exist.

- Recruiter candidates have a Whisper button that sends the whisper message
  instead of an invite; the player then stays out of scans for the re-invite
  window. The message box is multi-line and holds 500 letters; text over the
  255-character chat limit goes out as consecutive whispers. Whisper After
  Invite was removed, so confirmed invites no longer whisper.

- Dungeon Loot's Set Keybinding now replaces the selected key's current action,
  with the assigned key or Not bound in a separate read-only field beside the
  button. Failed changes restore both the overwritten action and prior shortcut.

- Reworked the Dungeon Loot launcher after the blue-square/non-moving report:
  native circular loot dice icon, explicit dimensions, Class Training-style ring,
  size/opacity controls and shared Edit Mode drag/coordinate integration. General
  now groups Quick Icon settings and provides direct Set/Clear Keybinding with
  current assignment, conflict checks and native account/character persistence.

- Added a standalone Dungeon Loot chest icon (shown while the module is enabled),
  freely draggable while unlocked, with saved position and General visibility,
  lock and reset controls. Added an unassigned Open Dungeon Loot action to native
  Key Bindings. Both open the dungeon index outside combat; the keybind remains
  available when the icon is hidden and never enables the module implicitly.

- Enhanced Experience Bar offers Use PTG Only / Use Existing Bar and independent
  Blizzard/Ellesmere XP hide toggles. Hides are opt-in, reversible and XP-only;
  provider saved settings remain untouched. Native coexistence testing pending.

- XP bar forecast priority is current XP, rested XP, then quest log XP. Quest
  tint is clipped beneath rested coverage so overlay colors no longer mix.

- Enhanced Experience Bar has independent Rested XP Overlay Color and Quest Log
  XP Overlay Color pickers, available while the main fill uses native XP colors.

- Added opt-in Enhanced Experience Bar under Questing & Leveling: flat/native
  Blizzard/SharedMedia textures, XP/rested/total-quest-log XP, full-height tinted
  overlays with independent opacity, session time/XP per hour, independent bar/
  session text controls with dash/dot separators and shared Edit Mode.
  Initial bar works per owner; revised native validation pending. See
  docs/ENHANCED_EXPERIENCE_BAR.md.

- Recruitment settings page no longer duplicates the Recruiter window: level
  range, levels per search, classes (All/None), Whisper After Invite and the
  whisper text are set only in the Recruiter window (`/ptgr`). Recruitment
  Status, Statistics, How It Works and the Invites section (Re-invite After
  (days)) were removed from the page, which now holds only Open Recruiter and
  the History resets. Saved values are unchanged (the re-invite window keeps
  its saved days, default 7); searching "whisper" or "classes" still finds
  Recruitment.

- Removed the per-letter gradient text from Dungeon Loot: dungeon card titles,
  section and bracket headings, boss/quest names, list entries and NPC
  subheaders now use solid theme colours. Tab underlines are a solid accent and
  bracket heading rules a plain hairline. Map pin rims are unchanged.

- Refreshed the Modern interface theme for contrast and focus: the sidebar is
  recessed below the canvas, popups and controls step up from it, and buttons,
  inputs, choices, checkboxes and slider tracks have edges you can find before
  hovering. Hover is a clear step brighter, selected choices show a full accent
  edge, the selected sidebar entry has a wider accent bar, ticked boxes carry
  an accent wash, sliders are thicker, and sections have more space between
  them. Text is softer off-white with brighter headings. Blizzard is unchanged.


- Added Monitor / Camp Buffs / Contributions quick jumps and an element overview near the top of Campfire Monitor. Expanded independent Contributions styling for window/border/background, row dimensions and spacing, icons, fonts, every text size/color/alignment, optional title gradient, visibility, tooltips and lock/offset controls. Preview and live kits share the same styling path.

- Fixed contribution editing after fractional drags by rounding managed coordinates and repairing affected offsets without resetting positions. Apply geometry after Show, keep the panel below the Edit Mode workspace, and snap numeric appearance edits to supported steps. Removed Crit/Int pickers; typed stats use the fixed existing palette.

- Fixed repeated Camp Contributions invalid-frame assertions: finish and show the panel before registering its position, retry unavailable geometry once on the next frame, then suppress event-driven retries and expose manual recovery if layout stays unavailable. Shared position safety checks and native item actions are unchanged.

- Removed the addon Camp Buffs countdown and timer controls; native tooltip duration remains. Grouped customizations by General, Campfire Icon, Camp Buffs and Camp Contributions. Fixed missing contribution rendering by anchoring before position registration; added contribution scale/opacity/background/reset controls and reduced status refresh to a secondary tool.

- Camp Buffs now drops native intro and parenthesized duration footer text. Added plain text color-wheel controls with optional header/timer gradients, compact toggle grids, concise help, detected kits, an inert Contributions preview and shared Edit Mode placement. Native visual acceptance pending.

- Removed duplicate duration-only footer text beneath Camp Buffs; the countdown stays in its subheading. Added a movable Camp Contributions popup for ready carried profession kits at a nearby fire, native click-to-place actions, per-visit dismissal and reopen/refresh controls. Native item placement/screenshots pending.

- Campfire elements now use shared Edit Mode handles, coordinates and saved positions. Added an orange/red Camp Buffs heading, native countdown with white-to-green/yellow/red urgency gradients, distinct stat colors and spell-ID filtering. Centered the camp icon above its status; no unsupported yards/navigation are fabricated.

- Fixed campfire movement with Move Windows and draggable previews; aura/font refreshes no longer reset dragged anchors. Added compact earned-buff lines and optional independently positioned buff text that remains while its earned buffs last.

- Gameplay Enhancements now has separate Loot Sparkles and Campfire Monitor tabs with per-feature switches. Added an opt-in native campfire proximity icon/text monitor, earned bonus details, appearance/position controls, preview and a clearly labeled profession guide. Campfire native validation/screenshots pending.

- Added default-off Loot Sparkles under Questing & Leveling -> Gameplay Enhancements, with quest/node/corpse switches, animated glints, optional object names/range text, appearance controls and owned client-setting restoration. Native validation and screenshots pending; see docs/LOOT_SPARKLES.md.
- Added interface themes: Dashboard > Appearance > Interface Theme chooses
  Modern (default, unchanged) or Blizzard (stock dialog border and stone, red
  push buttons, stock checkboxes, input borders and slider knob, the game font
  with drop shadows, and softened gold/parchment text). The choice is saved per
  profile and applies after reloading the interface.
- Restyled the Threat Meter panel: graphite panel with a hairline border and
  header strip, flat class-coloured bars, the interface font and plain empty
  states. Your own row carries an accent edge that turns amber near pulling.
- Settings labels left blank on the first open after a fresh game launch (the
  sidebar and window title) now fill themselves in shortly after the window opens.

- Added clear In your log / Completed labels to Dungeon Loot quest lists/details.
  Dungeon tiles now recognize character completion history, show All quests
  completed when every eligible task is finished, and put larger pickup counts
  at bottom right. Grouped repeated titles only when mandatory prerequisite
  links prove the same chain; all stages remain available through compact stage
  buttons. Removed 15 duplicated catalog listings (Ruins: six Horde tasks).
  Centered dungeon titles with adjacent faction emblems, reversed/underlined
  Suggested Starting Levels headings and added a compact level-bracket jump strip.

- Dungeon Loot now automatically hides quests and prerequisites for the opposite
  faction or another class. Dungeon cards show the character's quest-log count
  out of faction/class-eligible catalog quests, plus pickup progress for their
  class-specific quests. Counts update while the browser is visible; the faction
  control is now an automatic identity badge. SFK collection stages count toward
  their listed reward-step quest without double-counting the chain.

- Finished renaming from ModeTools: the addon folder, TOC, settings variable
  (`PTGToolsDB`) and frame names now use Play The Game Tools names. Open
  configuration with `/ptg`; `/modetools` and `/mode` were removed. Settings are
  adopted automatically once SavedVariables/ModeTools.lua is renamed to
  PlayTheGameTools.lua.
- Added a Threat Meter module (Quality of Life, off by default): a plain list of
  threat on your current hostile target for you and your party or raid, tanking
  first, then highest percentage. Optional Show Pets (off by default), Hide Out
  of Combat while locked, Lock Threat Meter and Reset Position.

- Made Dungeon Loot standalone: bundled the GPLv3 Lootified 1.2.0 data catalog
  with its full license, source attribution and editable Lua. Removed the
  DungeonJournal dependency and external artwork paths. Native world-coordinate
  conversion supports recorded pickup/return locations without Questie. Retained
  SFK class quests and the accepted UI; incomplete/newer records remain labeled.

- Expanded the accepted SFK browser to every recorded Forever dungeon/wing:
  31 playable entries and four non-clickable previews in the current source.
  Added sorted suggested-starting-level groups, per-dungeon scenes/counts/region
  emblems, a fixed dungeon context header and independent selection routing.
  Selected-dungeon normalization keeps item/location work bounded. Recorded
  giver-name joins and explicit entrance proxies improve map/copy coverage;
  missing or ambiguous locations remain unavailable. No upstream media copied; data bundling is described above.

- Replaced invisible loose map markers with managed native map pins using an
  addon-owned XML template, normalized positioning, zoom compensation and the
  native topmost frame level. Added pool lifecycle/load-order validation and
  actionable marker errors, including failures inside map refresh callbacks.

- Tightened SFK quest spacing, added glowing gray NPC subheaders and retained
  useful location hints. Objective map actions are removed. Pickup/turn-in actions
  now pair View on Map with Copy Coordinates (preselected field, Ctrl+C).
  Added blue-gradient tab underlines and cleaner centered map symbols with blue
  borders and a short hide tooltip. Lightened/shrank dungeon card text bands.

- Updated Dungeon Loot map opening/layout handling with the native zone-opening
  API, bounded redraws and canvas rebinding. Custom markers remain independent
  of quest ownership. Added compact View on Map buttons, removed approximation
  suffixes, numbered quest steps, and applied the requested blue/red/gold gradients.

- Dungeon Loot headers now use amber/rose/violet with a subtle static glow. Map
  targets use larger contrasting labeled icons, dismissible by right-click.
  Added an owned, attributed SFK pickup/turn-in planning catalog for all seven
  quests, usable without Questie. Points remain planning estimates; interior destinations
  use explicit entrance proxies. Optional sources may still enrich patrols.

- Refined Dungeon Loot quest alignment, gradient headings, always-visible notes,
  class colors and Chain indicators. Fixed the search/faction anchor overlap.
  Added experimental OOC quest-map buttons with native !/? markers and ordered
  patrol lines from optional installed QuestieDB/Questie data. Missing coordinates
  stay unknown; source tables and other addons are not modified.

- Top-aligned Dungeon Loot item icons/text with enough row height. Bosses with up
  to five items now show client tooltip text inline; six or more stay compact.
  Native tooltip-data updates refresh visible details without polling. Shortened
  and tightened the SFK loading-screen crop to exclude its logo/loading bar.

- Dungeon Loot now keeps a persistent boss/quest list beside its selected detail
  pane. The first entry opens automatically; switching entries updates loot or
  quest details in place and preserves list scroll. Quest details are condensed
  to objective, pickup, turn-in and rewards, with expandable notes/prerequisites.
  Removed boss/quest back navigation and redundant reward prose.

- Refined Dungeon Loot into an SFK-only loading-screen card grouped by suggested
  levels, with boss/rare/quest totals and a Horde territory emblem. Added native
  boss portrait grids, quest faction emblems and grouped acquisition/reward
  sections. Moved the compact Refresh control and attribution to General.
  Other dungeon entries and repeated implementation descriptions were removed.

- Added the off-by-default Dungeon Loot SFK pilot under Questing & Leveling:
  dungeon index, boss/source loot with native item tooltips, and dungeon quests
  with pickup/turn-in locations, prerequisites and rewards. Reads the separately
  installed, enabled DungeonJournal at runtime; no third-party tables are bundled.
  Includes name search and quest faction filtering. Native review is pending.
  See docs/DUNGEON_LOOT.md.

- The guild ding message now includes the time it took to level on the first
  level-up of a session. With Time to Level on, Class Training requests /played
  once per login or reload (the client prints its usual two /played lines) and
  adds the server's time played at that level. The level-up window's Time to
  level line uses the same value. If /played is unavailable it falls back to
  the in-session clock as before.
- Replaced the Recruitment module with the guild's standalone recruiter flow:
  class x level-range Who searches that split capped ranges, a Recruiter window
  (`/ptgr`), a Ctrl+C copy-name box for Guild > Add Member in place of the blocked
  direct invite and chat drafts, optional whisper after a confirmed invite,
  invite/join/decline statistics, a re-invite window (default 7 days) and a
  never-invite list. Each manual Scan clears the candidate list. Existing level
  range and message are kept; Mark Contacted entries now expire after the
  re-invite window and Skip entries become never-invite entries. The zone filter
  was removed.
- Redesigned the settings window: flat graphite surfaces, 1px hairlines and square
  corners in place of the textured panels. One mint accent marks on, selected
  and focused states only. Headings and body text use neutral colors.
- New page header with the page title, a one-line description and the module
  switch. The window title no longer repeats the page name.
- Dashboard module rows show each module's description. Sidebar, section tabs and
  category tabs use a left accent bar or underline for the selected item.
- Settings, behavior, frame names, commands and SavedVariables are unchanged.

## 0.2.0-beta.1 — Forever beta candidate

- Renamed Forever to Play The Game Tools for the Play The Game guild. Presentation
  text and release naming only; settings, behavior, styling and commands retained.

Initial public-release candidate prepared for review; not yet published.

- Unified modular configuration, saved settings and supported preview/position tools.
- Combat Timer with configurable appearance and placement.
- Optional Auto Loot, quest and merchant automation with conservative checks.
- Current-class training catalogs for all nine Forever classes; spellbook refresh,
  training tabs, reference costs, shortcut popout and level-up window/options.
- Existing explicit preferences retained; new Class Training preference defaults on.

Known limits: training catalog/prerequisite/cost accuracy needs native evidence;
recent UI changes require native acceptance. Auto Gossip, development prototypes
and Retail gameplay modules are not included. See README and TESTING for details.

# Play The Game Tools

**By Mode and Prox** · WoW Forever · Release 0.4.1

Play The Game Tools brings useful everyday tools into one modular addon with a unified dark
configuration interface. Enable the features you want, adjust their appearance,
and keep your settings between sessions. Open configuration with `/ptg`.

This distribution is for **WoW Forever only**. It does not include Retail gameplay
modules. The project display name is Play The Game Tools; the addon is named Play The Game Tools.

## Included features

- **Settings:** the page pinned at the bottom of the sidebar: the interface
  **Theme** (Modern, Blizzard, mode), nine **Class colors**, **Fast loot**,
  **Hide red error text**, **Camera distance**, account-wide profiles with
  import/export (**Active profile**, **Manage**) and **About**. Displays use the
  built-in font, surface and edge; each display is styled in **Layout**.
  Open `/ptg` → **Settings**; [details and native checks](docs/GLOBAL_SETTINGS.md).
- **Experience Bar:** opt-in under Questing & Leveling; current/rested/total-quest-log XP,
  full-height tinted overlays, session time/XP per hour, and Layout for
  movement and styling (Scale, Opacity, Text size, Background).
  Choose PTG or existing XP bars, with opt-in native/Ellesmere XP-only hiding.
  See [behavior, limits and testing](docs/ENHANCED_EXPERIENCE_BAR.md).

- **Buff Reminders:** opt-in reminders for your class buffs, poisons, imbues,
  totems, group buffs and food, for your class only, with click-to-reapply,
  choice menus that remember what you used last, and a group watcher. It
  replaced Rogue Tools. See [behavior and checks](docs/BUFF_REMINDERS.md).

- **Combat Timer:** player combat elapsed time, configurable appearance and
  positioning, with preview and editing controls.
- **Automation:** optional quest acceptance/turn-in and
  merchant junk selling/personal-funds repair, with conservative eligibility
  checks and a selectable modifier to keep quest interactions manual.
- **Class Training:** automatically selects your current class from all nine
  Forever classes. Browse To Learn, Upcoming, Learned and Directory; refresh from
  your spellbook and trainer interactions; see reference training costs; use a
  shortcut in the Quick Actions ring and scrollable training popout. Level-up alerts have a preview
  and optional time-to-level, money and profession summaries.
- **Quick Access and Food Bar:** configurable profession/utility access, food
  selection and optional bandages with existing native click/combat guards.
- **Cooldown Profits:** opt-in; ranks transmutes, Mooncloth and the Salt
  Shaker by the gold each earns a day at Auctionator's last scanned prices,
  less the 5% auction house cut and materials. **Open Cooldown Profits**
  shows your learned plan, what learning each recipe would add, ready times
  and a hover breakdown; an optional chat line says when one is ready.
  Auctionator is optional. See [Cooldown Profits](docs/COOLDOWN_PROFITS.md).
- **Threat Meter:** opt-in threat list for your current target with class-colored
  bars and percentages; pets are optional and off by default.
- **Map Labels:** opt-in under Quality of Life; icons and names on the world map
  for your class's and professions' trainers (or all, or none), banks, auction
  houses, inns, flight masters and more, with faction, size and name options.
  Locations: Efficient Games data (CC BY 4.0), with Classic positions from CMaNGOS
  classic-db (GPL-3.0) filling gaps; see [Map Labels](docs/CITY_LABELS.md).
- **Guild:** opt-in; **Open Guild** (or `/ptgr` for Recruit) opens one Guild
  window with two tabs. **Roster** totals each class, lists every guild member
  by class with levels, an online marker and hover details, plus a search
  (name, class, race, zone, rank, notes or level) and Class/Status filters, and
  breaks the guild down by level, rank, race, last online and zone. Read-only;
  nothing about the roster or searches is saved. **Recruit** runs Who sweeps by
  level range and class (capped ranges are split and searched again), with a
  copy-name box for Guild > Add Member, per-player recruitment whisper button,
  a re-invite window, and a **History** menu for the never-invite list, invite
  history and invite/join/decline statistics.
- **Loot Sparkles:** opt-in Gameplay Enhancements under Questing & Leveling; clearer quest objects, herbs, ore and lootable corpses with optional names and range text. Custom indicators pause in combat.
- **Campfire Monitor:** Gameplay Enhancements tab with an optional native nearby-fire icon/text display, compact earned bonuses in a joined or separately movable window, Layout positioning and styling, and a profession reference guide. Campfire monitoring starts off. Includes a movable Camp Contributions popup for ready carried profession kits, with native click-to-place actions, detected-kit summary, safe sample preview and shared Edit Mode positioning. Each of the three campfire displays is styled in Layout; the page keeps their show/hide switches.
- **Shared configuration:** independent module switches, saved settings, appearance
  controls and positioning/preview tools where supported by the module.

## Collaborate

This is the standalone public **Forever-only** source repository for the Play The
Game guild. Clone or fork [ModeVibeCodes/PlayTheGameTools](https://github.com/ModeVibeCodes/PlayTheGameTools).
See [CONTRIBUTING.md](CONTRIBUTING.md) for branches and pull requests and
[the development guide](docs/DEVELOPMENT.md) for tests, packaging and installation.
All addon code is editable under `PlayTheGameTools/`; this checkout needs no other repository.
There is no automatic synchronization with another checkout or live installation.

## Install

Once a release has been published, download the `PlayTheGameTools-<version>-forever.zip`
asset from this repository's Releases page. Close WoW and extract it into your
Forever client's `Interface/AddOns` directory. The result must be
`Interface/AddOns/PlayTheGameTools/PlayTheGameTools.toc`. Start WoW and enable Play The Game Tools in AddOns.
Upgrading from a build installed as `Interface/AddOns/ModeTools`: with WoW closed, delete that folder and install this one, then rename `WTF/Account/<ACCOUNT>/SavedVariables/ModeTools.lua` to `PlayTheGameTools.lua`. If a `PlayTheGameTools.lua` already exists there, it belongs to the retired standalone recruiter of the same folder name; back it up first. Your settings are adopted on the next login and nothing is reset.

For client-managed installation after publication, choose Forever in WowUp, open
Get Addons → Install from URL, and use this repository's URL. Select the appropriate
testing channel if needed and confirm the offered version. A direct ZIP URL is a
one-time installation; use the repository source for recurring updates. See
[WowUp's installation guide](https://wowup.io/guide/get-addons/overview).

Installable files are attached release assets. GitHub's automatic source-code ZIP
is not the installable package. Use one addon manager/source for this folder.

## First use and beta limits

Class Training defaults on for new preferences and preserves an existing explicit
off setting. Combat Timer and Automation default off; enable them individually
in configuration. Automation can accept/complete quests, sell eligible junk and
spend personal funds when enabled. Review its switches before use. Gray equipment
selling requires a separate opt-in. The addon no longer has an Auto Loot
switch; the game's own Auto Loot option is left to the player, and **Settings →
Game → Fast loot** works independently of Automation.

Training costs are catalog estimates before discounts, not guaranteed trainer
offers. Eligibility can be uncertain; pet training, tomes, quest acquisition and
all special training cases are not comprehensively covered. No cross-class browser
is provided. Gossip dialogue is never automated. Development prototypes
and Retail-only features are excluded.

Static checks do not establish in-game behavior; the
candidate testing checklist is in [TESTING.md](TESTING.md). Recent popout/all-class
behavior and native Automation acceptance still need the results recorded there.
Screenshots will be added later.

## Updates and feedback

Public updates are released when Mode approves a new version; development changes
do not automatically publish. Close WoW when updating and retain your own settings.
Do not delete SavedVariables as a routine update step.

Contact **Mode on Discord: NoJumperMike** as the primary support method, also shown
on the in-game dashboard. Include addon version, Forever build, class/level, exact
steps, expected/observed behavior and Lua error text if present. Remove personal
information from attachments. This repository's Issues tab, when enabled, is an
additional reporting option.

## License and credits

Original code retains its [MIT grant](LICENSE). Distributions containing the
bundled Dungeon Loot data are provided under [GPLv3](LICENSES/GPL-3.0.txt);
editable source and attribution ship with the package. See
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) for training-catalog attribution
and artwork ownership, including the Map Labels location data from Efficient
Games (CC BY 4.0) and CMaNGOS classic-db (GPL-3.0). WoW and Blizzard assets remain the property of Blizzard
Entertainment. Play The Game Tools is an independent community addon.

## Dungeon Loot

With Dungeon Loot enabled, click the Quick Actions button, then its loot icon, to open the dungeon
index. General -> Quick Icon has size and opacity controls; the icon is in the
ring while the module is on, and shared Edit Mode moves the ring. General -> Keybinding lets you assign or clear a key
there; WoW Key Bindings also exposes Open Dungeon Loot. No key is assigned
automatically. Choosing a key replaces its existing action; the field beside
Set Keybinding shows the assigned key or Not bound. Opening and
binding changes require being outside combat.

Questing & Leveling -> Dungeon Loot is off by default and includes its own
catalog. **DungeonJournal, Lootified and Questie are not required.** The catalog
contains 31 browsable dungeon/wing entries and four unavailable previews, grouped
by suggested starting level. Cards show how many faction/class-eligible quests
are in your log, with a separate class-quest pickup line and completion status.
Fully finished dungeons show All quests completed. Repeated quest-chain stages
count as one task with their details retained. A compact bracket strip jumps to
level groups. Quest lists and
prerequisites automatically exclude other factions/classes. Totals are catalog
coverage, not checks of current level or prerequisite availability.
Boss loot, quest steps, prerequisites, rewards and
native map/copy controls retain the accepted Shadowfang Keep layout.

Recorded pickup/turn-in positions use native map conversion, with the owned SFK
planning points retained. Missing positions keep their text without map controls.
Optional Questie APIs can supplement locations; quest-log ownership never gates
our pins. Copy Coordinates selects text for Ctrl+C. Artwork uses native client
textures only, with an icon fallback.

The licensed snapshot predates some newest Forever additions. Classic reference
records and incomplete entries are labeled; this is not a completeness or current
server-availability guarantee. See [coverage and native checks](docs/DUNGEON_LOOT.md)
and [catalog sources and license terms](CATALOG_SOURCES.md). Standalone native
review and real screenshots remain pending.

# Feature registry

Every module, where players find it, its saved ID and where its code lives.
Module code is `PlayTheGameTools/Modules/<Folder>/`; its settings page is
`PlayTheGameTools_Options/Modules/<Folder>/Settings.lua`
(see [Architecture](ARCHITECTURE.md)). Unless a doc says otherwise, features
are covered by mock tests and wait for native confirmation in game.

| Module | Sidebar | Saved ID | Folder | Doc |
| --- | --- | --- | --- | --- |
| Combat Timer | Combat | `combatTimer` | `CombatTimer` | [Combat Timer](COMBAT_TIMER.md) |
| Threat Meter | Combat | `threatMeter` | `ThreatMeter` | [Threat Meter](THREAT_METER.md) |
| Trinket Swap | Combat | `trinketSwap` | `TrinketSwap` | [Trinket Swap](TRINKET_SWAP.md) |
| Buff Reminders | Buffs & Reminders | `buffReminders` | `BuffReminders` | [Buff Reminders](BUFF_REMINDERS.md) |
| Campfire Monitor (with Camp Contributions) | Buffs & Reminders | `campfireMonitor` | `CampfireMonitor` | [Campfire Monitor](CAMPFIRE_MONITOR.md), [Camp Contributions](CAMP_CONTRIBUTIONS.md) |
| Class Training | Questing & Leveling | `foreverClassTraining` | `ClassTraining` | [README](../README.md) |
| Experience Bar | Questing & Leveling | `enhancedExperienceBar` | `ExperienceBar` | [Experience Bar](ENHANCED_EXPERIENCE_BAR.md) |
| Loot Sparkles | Questing & Leveling | `lootSparkles` | `LootSparkles` | [Loot Sparkles](LOOT_SPARKLES.md) |
| Cooldown Profits | Professions | `cooldownProfits` | `CooldownProfits` | [Cooldown Profits](COOLDOWN_PROFITS.md) |
| Profession & Food Bars | Professions | `foreverQuickAccess` | `QuickAccess` | [README](../README.md) |
| Automation | Utility | `foreverAutomation` | `Automation` | [README](../README.md) |
| Guild (Roster and Recruit) | Utility | `foreverRecruitment` | `Guild` | [README](../README.md) |
| Map Labels | Utility | `cityLabels` | `CityLabels` | [Map Labels](CITY_LABELS.md) |
| Optimizations | Utility | `optimizations` | `Optimizations` | [Settings sidebar](SETTINGS_SIDEBAR.md) |
| Quick Action Keyring | Utility | `quickActions` | `QuickActions` | [Quick Actions](QUICK_ACTIONS.md) |
| Developer Mode | `/ptg dev` | `foundation` | `Developer` | this registry |

Settings pages that are not modules: **Home** and **Settings** (theme, class
colours, animations, profiles, credits); see [Settings](GLOBAL_SETTINGS.md) and
[Settings sidebar](SETTINGS_SIDEBAR.md).

## Retired module IDs

Older profiles may still carry these tables; they are kept or dropped as noted
and old profile strings still import (`addon.retiredModules`).

| ID | Became | Saved table |
| --- | --- | --- |
| `foreverRogue` (Rogue Tools) | Buff Reminders | kept, unread after a one-time adoption |
| `foreverGuildRoster` (Guild Roster) | Guild | kept, unread after a one-time adoption |
| `dungeonLoot` (Dungeon Loot) | removed | dropped when a profile is next validated ([checks](../TESTING.md#dungeon-loot-removal)) |

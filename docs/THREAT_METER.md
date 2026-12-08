# Threat Meter

Opt-in module (`threatMeter`, Combat). Threat on your current hostile target
for you and your group, with optional pets. Reads only the client's
`UnitDetailedThreatSituation`; plain frames, so it updates, shows and hides in
combat.

## What it does

- **Meter** (`PlayTheGameToolsThreatMeterFrame`, Layout element
  `threatMeter`): a header with the target's name and one bar per group
  member, the mob's target first, then by raw threat. Your row has a marker in
  its own gutter left of the bar. Close to pulling (at the **Warning
  Threshold**, 90% by default) the marker turns red and a red frame surrounds
  your bar.
- **Warnings**: an optional sound and an optional flash at the screen's edges
  when your threat crosses the threshold, and optionally when you take aggro.
  Each fires once per crossing, at most once per **Warning Cooldown**, from
  live threat only. Previews and Layout samples never alert.
- **Samples**: in Layout (Edit Mode), **Test on Screen** and the settings
  preview, a meter with no live threat shows a sample group on a Training
  Dummy at its real size. When the client provides no threat data it says so
  instead.
- **Placement** is in Edit Mode. Its Style card keeps Scale, Opacity, Text size
  and Background, applied on top of the page's settings.

## Settings page

`/ptg` → sidebar **Threat Meter**. The preview sits on top with **Static**,
**Animated** (your threat climbs past the tank's), **Test on Screen**, **Pop
Out**, **Collapse** and sample buttons **Close to Pulling**, **Solo** and **No
Target**. Five tabs below:

| Tab | Section | Rows |
| --- | --- | --- |
| General | Visibility | **Show Pets**, **Hide Out of Combat**, **Hide When Solo**, **Hide Without Threat**; Availability (only when the client has no threat data) |
| General | Rows | **Max Rows** (1–25), **Bar Order** (highest on top or at the bottom), **Always Show My Row**, **Keep Space for Max Rows** |
| General | Header | **Show Header**, **Header Title** (target's name or "Threat"), **Header Height** |
| General | Size and Layer | **Width**, **Padding**, **Frame Strata** |
| Bars | Bars | **Bar Texture**, **Bar Height**, **Bar Spacing**, **Fill Direction** |
| Bars | Bar Colors | **Bar Colors** (class colors, by threat green to red, one color), **Bar Color**, **Pet Color**, **Your Bar Opacity**, **Other Bars Opacity** |
| Bars | Your Row | **Show Your Marker**, **Marker Width** |
| Text | Font | **Font** (Interface Font, Settings Font, Game, Chat or shared media), **Outline**, **Text Shadow**, **Show Rank Numbers** |
| Text | Text Sizes | **Title Size**, **Name Size**, **Value Size** |
| Text | Text Content | **Value Shows** (percent, threat amount, both, none), **Name Color** (text color or class colors) |
| Frame | Colors | **Colors** (Interface Theme or Custom Colors); with Custom: **Panel Colors** (Panel, Header, Border) and **Text and Track** (Text, Track, Marker) |
| Frame | Background and Border | **Background Opacity**, **Background Texture**, **Border Style** (Theme Outline, None, Thin or shared media) |
| Frame | Reset | **Reset Appearance** |
| Warning | Close to Pulling | **Warning Threshold** (50–100%), **Warning Color**, **Red Frame Around Your Bar**, **Red Marker**, **Also Warn When You Pull** |
| Warning | Sound | **Play a Sound**, **Sound** (Blizzard Warning or shared media), **Test Sound** (**Play Sound**) |
| Warning | Screen Flash | **Flash the Screen Edges**, **Flash Color**, **Flash Strength**, **Test Flash** (**Flash Now**) |
| Warning | Repeat | **Warning Cooldown** (1–30 s) |

Appearance settings are refused in combat (the settings window also closes
in combat). Reset Appearance returns every appearance setting to its default
and keeps the position, the switches and the Style card.

## Saved data

`threatMeter` keeps `showPets`, `hideOutOfCombat`, the retired `locked` and the
old `x`/`y` (mirrored from Edit Mode), plus the new switches `hideSolo` and
`hideNoTarget`. Appearance is `threatMeter.appearance`, every key with its
default, range and choices in `Modules/ThreatMeter/Data.lua`
(`ThreatMeterData.APPEARANCE`). Defaults draw the meter exactly as before:
220 wide, 22 header, 18-high bars 2 apart, the theme's colors, class-colored
bars at 70% (yours 90%), red warning at 90%, no sound or flash. With **Colors**
on **Interface Theme** the theme paints the panel, header, track, outline, text
and marker; the custom colors start as the Modern theme's. Profile validation
refuses unknown choices and numbers out of range.

## Code

`Data.lua` (settings, validation, samples), `Init.lua` (module, preview
states), `Driver.lua` (threat data, events, visibility, samples),
`Display.lua` (frames and drawing, shared by the meter and the settings
preview), `Alerts.lua` (sound and flash). Settings page:
`PlayTheGameTools_Options/Modules/ThreatMeter/Settings.lua`.

## APIs

Threat data and units as before: `UnitDetailedThreatSituation`,
`UnitThreatSituation`, `UnitExists`, `UnitIsUnit`, `UnitGUID`, `UnitName`,
`UnitClass`, `UnitCanAttack`, `UnitIsDeadOrGhost`, `UnitIsConnected`,
`IsInRaid`, `GetNumGroupMembers`, `GetNumSubgroupMembers`, each read through
`addon.Core.IsPublic` (secret values are never compared). New for the
appearance and warnings, checked in Gethe/wow-ui-source `forever`:

- `StatusBar:SetReverseFill` (`SimpleStatusBarAPIDocumentation.lua`), called
  only when present.
- `Texture:SetGradient(orientation, minColor, maxColor)` with `CreateColor`
  (`SimpleTextureBaseAPIDocumentation.lua`), already used by
  Shared/Kit/Pages.lua; without it the flash bands are flat.
- `PlaySound(SOUNDKIT.RAID_WARNING)` as Forever's own `Blizzard_RaidWarning`
  calls it, and `PlaySoundFile` for shared-media sounds (both already used by
  Buff Reminders). Forever documents `C_Sound.PlaySound` with a
  `uiSoundSubType` argument rather than Retail's channel name, so there is no
  channel choice: the "Master" channel is asked for first and the plain call
  is the fallback.

Sound, flash appearance and the Fill Direction need native confirmation.

## Manual checks

| Check | Navigation | Action | Required state | Confirmation |
| --- | --- | --- | --- | --- |
| TM1 Unchanged look | `/ptg` → sidebar **Threat Meter** (enabled) | Compare the meter with check T6 in TESTING.md | First login after updating, never customised | Same header, bars, stripe and red warning as before |
| TM2 Preview and samples | `/ptg` → sidebar **Threat Meter** | Click **Close to Pulling**, **Solo**, **No Target**, then **Animated** | Out of combat | The preview shows each situation; Animated shows your bar climbing until you hold aggro; no sound or flash plays |
| TM3 Layout samples | `/ptg` → **Layout** (Edit Mode) | Look at the meter with no target | Out of combat | The meter shows the sample group at its full size, labelled with the Training Dummy |
| TM4 Bars and text | **Bars** and **Text** tabs | Set **Bar Colors** to **By Threat**, **Bar Height** 26, **Value Shows** **Both**, **Font** to a shared-media font with **Outline** **Outline** | Out of combat | Preview and meter follow each change |
| TM5 Custom colors | **Frame** tab | Set **Colors** to **Custom Colors**, change **Panel** and **Text** | Out of combat | The swatch rows appear only with Custom; the meter uses the chosen colors in both themes |
| TM6 Sound and flash test | **Warning** tab | Tick **Play a Sound** and **Flash the Screen Edges**; click **Play Sound** and **Flash Now** | Out of combat | The sound plays; red bands fade in and out along the screen edges |
| TM7 Live warning | **Warning** tab, then a group fight | With sound and flash on, build threat past the **Warning Threshold** without taking aggro, fall back, cross again within the **Warning Cooldown** | In combat, in a group with a tank | One sound and flash on the first crossing; none on a quick second crossing; again after the cooldown |
| TM8 Visibility | **General** → **Visibility** | Tick **Hide When Solo** and leave your group; tick **Hide Without Threat** and clear your target | Out of combat | The meter hides in each case and returns when grouped / when there is threat |
| TM9 Reset | **Frame** → **Reset** → **Reset Appearance** | Click it | Out of combat | The meter returns to the original look; position and switches kept |

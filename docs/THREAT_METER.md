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
- **Warning Text** (`PlayTheGameToolsThreatWarningTextFrame`, Layout element
  `threatWarningText`): where you pull aggro ("You pull at 130%": about 110% of
  the tank's threat in melee range, 130% at range, as the client reports it),
  how much threat you have left, or what percent is left. Hidden while you
  hold aggro unless you choose otherwise.
- **Threat Rank** (`PlayTheGameToolsThreatRankFrame`, Layout element
  `threatRank`): your place in the meter's order ("Rank 2 of 5", "2 / 5", "#2"
  or "2nd").
- **Reactive colors** for both texts: red at or above **Red From** (90%) or
  while you hold aggro, yellow while you are within the top **Yellow Within
  Top** ranks (5), green otherwise, or hidden below that (**Below That**).
  Red pulses unless **Pulse When Red** is off.
- **Warnings**: an optional sound and an optional soft glow from the screen's
  edges (four soft strips that fade toward the centre and blend at the
  corners). With **Flash Mode** on **One Color at the Warning Threshold** they
  fire when your threat crosses the threshold; with **Threat Windows** each
  window fires its own color as your threat climbs into it. Optionally taking
  aggro fires too. Each fires once per crossing, at most once per **Warning
  Cooldown** (per window), from live threat only. Previews and Layout samples
  never alert.
- **Displays**: the meter, Warning Text, Threat Rank and the screen flash each
  turn on or off on their own (**General** → **Displays**). Edit Mode shows
  all three displays while the module is on, so each can be moved; one that is
  turned off still shows there at full strength and never shows outside Edit
  Mode. The visibility
  switches apply to all of them.
- **Samples**: in Layout (Edit Mode), **Test on Screen** and the settings
  preview, displays with no live threat show a sample group on a Training
  Dummy at their real size (you at range, second, 78% of the way to pulling).
  When the client provides no threat data the meter says so instead.
- **Placement** is in Edit Mode, one place per display. The Style card keeps
  Scale, Opacity, Text size and Background, applied on top of the page's
  settings (Background has no effect on the two texts).

## Settings page

`/ptg` → sidebar **Threat Meter**. The preview sits on top with **Static**,
**Animated** (your threat climbs past the tank's), **Test on Screen**, **Pop
Out**, **Collapse** and sample buttons **Close to Pulling**, **Solo** and **No
Target**. It is kept small: the meter shows at most three bars there. On the
**Warning Text** tab it shows the Warning Text and Threat Rank instead (a text
that is turned off shows too, at full strength); on the other tabs it shows the meter, or the
texts that are on when the meter is off. Six tabs below:

| Tab | Section | Rows |
| --- | --- | --- |
| General | Displays | **Show Threat Meter**, **Show Warning Text**, **Show Threat Rank**, **Flash the Screen** |
| General | Visibility | **Show Pets**, **Hide Out of Combat**, **Hide When Solo**, **Hide Without Threat** (all displays and the alerts); Availability (only when the client has no threat data) |
| General | Reset | **Reset Appearance** |
| Meter | Rows | **Max Rows** (1–25), **Bar Order** (highest on top or at the bottom), **Always Show My Row**, **Keep Space for Max Rows** |
| Meter | Bars | **Bar Texture**, **Bar Height**, **Bar Spacing**, **Fill Direction** |
| Meter | Bar Colors | **Bar Colors** (class colors, by threat green to red, one color), **Bar Color**, **Pet Color**, **Your Bar Opacity**, **Other Bars Opacity** |
| Meter | Your Row | **Show Your Marker**, **Marker Width** |
| Meter Text | Font | **Font** (Interface Font, Settings Font, Game, Chat or shared media), **Outline**, **Text Shadow**, **Show Rank Numbers** |
| Meter Text | Text Sizes | **Title Size**, **Name Size**, **Value Size** |
| Meter Text | Text Content | **Value Shows** (percent, threat amount, both, none), **Name Color** (text color or class colors) |
| Frame | Header | **Show Header**, **Header Title** (target's name or "Threat"), **Header Height** |
| Frame | Size and Layer | **Width**, **Padding**, **Frame Strata** |
| Frame | Colors | **Colors** (Interface Theme or Custom Colors); with Custom: **Panel Colors** (Panel, Header, Border) and **Text and Track** (Text, Track, Marker) |
| Frame | Background and Border | **Background Opacity**, **Background Texture**, **Border Style** (Theme Outline, None, Thin or shared media) |
| Warning | Close to Pulling | **Warning Threshold** (50–100%), **Warning Color**, **Red Frame Around Your Bar**, **Red Marker**, **Also Warn When You Pull** |
| Warning | Sound | **Play a Sound**, **Sound** (Blizzard Warning or shared media), **Test Sound** (**Play Sound**) |
| Warning | Screen Flash | **Flash Mode** (One Color at the Warning Threshold, Threat Windows), **Flash Color** and **Test Flash** (**Flash Now**) with One Color, **Flash Strength**, **Glow Size** (40–400 px), **Flash Duration** (300–3000 ms), **Pulses** (1–3) |
| Warning | Threat Windows (Threat Windows mode) | **Window 1**–**Window 4** switches; per window on: **Window *n* From** (1–99%) with its color and **Test**; **Aggro Color** (with Also Warn When You Pull); **Keep Flashing in a Window** |
| Warning | Repeat | **Warning Cooldown** (1–30 s) |
| Warning Text | Warning Text | **Text Shows** (Pull Point, Threat Left, Percent Left, Pull Point and Threat Left), **Hide Text While You Have Aggro** |
| Warning Text | Threat Rank | **Rank Format** (Rank 2 of 5, 2 / 5, #2, 2nd), **Hide Rank While You Have Aggro** |
| Warning Text | Reactive Colors | **Text Colors** (Reactive or One Color); Reactive: **Red From** (50–100%), **Yellow Within Top** (1–25), **Below That** (Show in Green, Hide), **Reactive Colors** (Red, Yellow, Green); One Color: **Text Color** |
| Warning Text | Text Style | **Font**, **Outline**, **Text Size**, **Rank Size** (8–48), **Alignment**, **Text Opacity**, **Text Shadow**, **Pulse When Red** |

Threat Windows use the same measure as the Warning Threshold: percent of the
way to pulling aggro (100% pulls), so they behave the same in melee and at
range. Windows are taken lowest From first; a window covers its From up to
the next window's. Climbing into a higher window always fires; the same
window fires again only after the cooldown, or every cooldown while you stay
in it with **Keep Flashing in a Window**. With Threat Windows, the windows
decide when the sound and flash fire; the Warning Threshold still sets the red
frame and marker.

Appearance settings are refused in combat (the settings window also closes
in combat). Reset Appearance returns every appearance setting to its default
(meter on, both texts and the flash off) and keeps the positions, the
visibility switches and the Style cards.

## Saved data

`threatMeter` keeps `showPets`, `hideOutOfCombat`, the retired `locked` and the
old `x`/`y` (mirrored from Edit Mode), plus the new switches `hideSolo` and
`hideNoTarget`. Appearance is `threatMeter.appearance`, every key with its
default, range and choices in `Modules/ThreatMeter/Data.lua`
(`ThreatMeterData.APPEARANCE`), including the display switches (`showMeter`,
`showText`, `showThreatRank`, `warnFlash`), the flash (`flashSize`, `flashDuration`
in milliseconds, `flashPulses`, `flashMode`, `flashRepeat`, `flashAggroColor`,
`flashWindow1On`/`From`/`Color` to `flashWindow4…`) and the texts (`textShows`,
`textHideOnAggro`, `rankFormat`, `rankHideOnAggro`, `textColorMode`,
`textRedFrom`, `textYellowRank`, `textBelow`, `textRed`, `textYellow`,
`textGreen`, `textColor`, `textFont`, `textOutline`, `textShadow`, `textSize`,
`rankSize`, `textJustify`, `textOpacity`, `textPulse`). The two texts' places
are `positions.threatWarningText` and `positions.threatRank`. Defaults draw
the meter exactly as before: 220 wide, 22 header, 18-high bars 2 apart, the
theme's colors, class-colored bars at 70% (yours 90%), red warning at 90%, no
sound, flash or texts. With **Colors**
on **Interface Theme** the theme paints the panel, header, track, outline, text
and marker; the custom colors start as the Modern theme's. Profile validation
refuses unknown choices and numbers out of range.

## Code

`Data.lua` (settings, validation, samples), `Init.lua` (module, preview
states), `Driver.lua` (threat data, events, visibility, samples),
`Display.lua` (frames and drawing, shared by the meter and the settings
preview), `WarningText.lua` (Warning Text and Threat Rank: numbers, wording,
reactive colors, frames), `Alerts.lua` (sound, soft glow, Threat Windows). The
glow texture is built by `tools/build_threat_textures.py`. Settings page:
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
- `UnitDetailedThreatSituation`'s 4th value, `rawPercentage` (your threat as a
  share of the tank's), for the Warning Text, as Forever's own target frame
  shows it. Your pull point is `rawPercentage*100/scaledPercentage`; threat
  left is `rawThreat*(100/scaledPercentage-1)`. Secret values (restricted
  threat) and the 255 cap are left out: the text then falls back to threat or
  percent left, or hides.
- The glow: the addon's own white texture
  (`Media/Textures/ThreatMeter/EdgeGlow.tga`), turned per edge with
  `Texture:SetTexCoord`, tinted with `SetVertexColor`, `SetBlendMode("BLEND")`.
- `PlaySound(SOUNDKIT.RAID_WARNING)` as Forever's own `Blizzard_RaidWarning`
  calls it, and `PlaySoundFile` for shared-media sounds (both already used by
  Buff Reminders). Forever documents `C_Sound.PlaySound` with a
  `uiSoundSubType` argument rather than Retail's channel name, so there is no
  channel choice: the "Master" channel is asked for first and the plain call
  is the fallback.

Sound, the glow's look, the Warning Text numbers in melee and at range, and
the Fill Direction need native confirmation.

## Manual checks

| Check | Navigation | Action | Required state | Confirmation |
| --- | --- | --- | --- | --- |
| TM1 Unchanged look | `/ptg` → sidebar **Threat Meter** (enabled) | Compare the meter with check T6 in TESTING.md | First login after updating, never customised | Same header, bars, stripe and red warning as before |
| TM2 Preview and samples | `/ptg` → sidebar **Threat Meter** | Click **Close to Pulling**, **Solo**, **No Target**, then **Animated** | Out of combat | The preview shows each situation; Animated shows your bar climbing until you hold aggro; no sound or flash plays |
| TM3 Layout samples | `/ptg` → **Layout** (Edit Mode) | Look at the meter with no target | Out of combat | The meter shows the sample group at its full size, labelled with the Training Dummy |
| TM4 Bars and text | **Bars** and **Text** tabs | Set **Bar Colors** to **By Threat**, **Bar Height** 26, **Value Shows** **Both**, **Font** to a shared-media font with **Outline** **Outline** | Out of combat | Preview and meter follow each change |
| TM5 Custom colors | **Frame** tab | Set **Colors** to **Custom Colors**, change **Panel** and **Text** | Out of combat | The swatch rows appear only with Custom; the meter uses the chosen colors in both themes |
| TM6 Sound and flash test | **General** → **Displays**, then **Warning** tab | Tick **Flash the Screen**; on **Warning** tick **Play a Sound**; click **Play Sound** and **Flash Now**; set **Glow Size** to 300 and **Pulses** to 3, click **Flash Now** again | Out of combat | The sound plays; a soft red glow rises from all four screen edges and fades toward the centre with no hard lines or square corners, then fades out; the second flash reaches further in and pulses three times |
| TM7 Live warning | **Warning** tab, then a group fight | With sound and flash on, build threat past the **Warning Threshold** without taking aggro, fall back, cross again within the **Warning Cooldown** | In combat, in a group with a tank | One sound and flash on the first crossing; none on a quick second crossing; again after the cooldown |
| TM8 Visibility | **General** → **Visibility** | Tick **Hide When Solo** and leave your group; tick **Hide Without Threat** and clear your target | Out of combat | The meter (and any text that is on) hides in each case and returns when grouped / when there is threat |
| TM9 Reset | **General** → **Reset** → **Reset Appearance** | Click it | Out of combat | The meter returns to the original look, both texts and the flash turn off; positions and visibility switches kept |
| TM10 Displays and Edit Mode | **General** → **Displays**, then **Edit Mode** | With every switch at its default (texts off), open Edit Mode; drag **Threat Warning Text** and **Threat Rank**; close Edit Mode; tick **Show Warning Text** and **Show Threat Rank**, untick **Show Threat Meter** | Out of combat | In Edit Mode the meter and both texts show with their labels and outlines; the two texts show at full strength even while off and move to where you drop them; after closing, the texts show at those places only once ticked, and the meter is hidden live but still placeable in Edit Mode |
| TM15 Preview | `/ptg` → sidebar **Threat Meter** (from another page, and again after closing and reopening the window) | Look at the preview right away on **General**, without clicking anything; click the **Warning Text** tab; click **Close to Pulling** | Out of combat | The meter preview shows at once, at full size, at most three bars, and the settings rows are visible below it; on **Warning Text** the preview swaps to "You pull at 130%" and "Rank 2 of 5" at full strength (even while off); Close to Pulling turns them red |
| TM11 Warning Text live | **Warning Text** tab, then a group fight | Leave **Text Shows** on **Pull Point**; attack the tank's target from range, then from melee range | In combat, in a group with a tank | The text reads about "You pull at 130%" at range and about "You pull at 110%" in melee; it is yellow while you are in the top five, red (pulsing) from 90%, and hides when you take aggro |
| TM12 Rank and reactive colors | **Warning Text** → **Reactive Colors** | Set **Yellow Within Top** to 1 and **Below That** to **Hide**; fight in a group behind the tank | In combat, in a group with a tank | Threat Rank and Warning Text hide while you are second or lower and under 90%; they appear red at 90% or more |
| TM13 Threat Windows | **Warning** → **Screen Flash** → **Flash Mode** **Threat Windows** | Click each window's **Test**; then build threat in a group fight from under 70% past 95% without taking aggro | In combat, in a group with a tank | Each Test flashes that window's color; live, the glow flashes yellow near 70%, orange near 85%, red near 95%, once each; a quick dip and return to the same window stays quiet within the cooldown |
| TM14 Aggro window | **Warning** tab | With **Threat Windows**, tick **Also Warn When You Pull**, pick an **Aggro Color**; take aggro in a group | In combat | The glow flashes the aggro color when you take aggro |

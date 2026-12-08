# Combat Timer

Opt-in module (`combatTimer`, Combat). A small display that counts how long
you have been in combat. A fight already underway when the module turns on is
timed from that moment.

## What it does

- **Display** (`PlayTheGameToolsCombatTimerFrame`, Layout element
  `combatTimer`): the elapsed time while you are in combat. With **Combat
  visibility** set to **Always Visible** it stays on screen out of combat too.
- **Placement** is in Edit Mode (Layout). Its Style card keeps its four
  controls (Scale, Opacity, Text size, Background), applied on top of the
  page's settings: Text size multiplies **Size**, Scale multiplies **Scale**,
  and Background off hides the background and border.

## Settings page

`/ptg` → sidebar **Combat Timer**. The preview sits on top with **Static**,
**Animated**, **Test on Screen**, **Pop Out**, **Collapse** and an **Out of
Combat Sample** button that shows the out-of-combat look. Three tabs below:

| Tab | Section | Rows |
| --- | --- | --- |
| General | Behavior | Combat visibility (**Always Visible** / **Only in Combat**) |
| General | Out of Combat | **Out of Combat Shows** (Zero or Last Fight's Time), **Keep After Combat** (0–60 s on screen after a fight) |
| General | Time | **Time Format** (01:23, 1:23, 0:01:23, 01:23.4, tenths under a minute, 83, 83.4), **Brackets** (none, round, square), **Label** (None, Combat, Custom Text), **Label Text** (custom, up to 24 letters), **Label Position** (before or after the time) |
| Text | Font | **Font** (Settings Font, Game, Chat or any shared-media font), **Size** (8–72), **Outline** (None, Outline, Thick, Monochrome, Monochrome Outline), **Alignment** |
| Text | Text Color | **Text Color**, **Text Opacity**, **Use Out of Combat Color**, **Out of Combat Color** |
| Text | Shadow | **Text Shadow**, **Shadow Color**, **Shadow Opacity**, **Shadow Distance** |
| Frame | Background | **Background Color**, **Background Opacity**, **Background Texture** |
| Frame | Border | **Border Style** (Default (Thin), None, Thin or shared media), **Border Color**, **Border Opacity**, **Border Size** (0 = the border's own) |
| Frame | Size and Layer | **Frame Size** (fit the text or fixed), **Width**, **Height**, **Scale**, **Frame Strata** |
| Frame | Reset | **Reset Appearance** |

Rows that apply to one choice appear only for it (Label Text for Custom Text,
Width and Height for a fixed size, shadow rows while the shadow is on). Search
finds every row and opens its tab.

Settings that change the frame's size, font or anchors are refused in combat
(the settings window also closes in combat); colors are not. Reset
Appearance returns every appearance setting to its default and keeps the
position, visibility and Style card.

## Saved data

`combatTimer.appearance` in the profile. The first eight keys existed before
and keep Shared/Runtime/Database.lua's defaults: `font`, `fontMedia`,
`fontSize`, `outline`, `textColor`, `backgroundColor`, `backgroundOpacity`,
`scale`. Added with the appearance rows and filled by
`Modules/CombatTimer/Init.lua` (`timer.APPEARANCE`): `timeFormat`, `brackets`,
`label`, `labelText`, `labelPosition`, `outlineStyle`, `shadow`, `shadowColor`,
`shadowOpacity`, `shadowOffset`, `textOpacity`, `justify`, `idleColorEnabled`,
`idleColor`, `idleText`, `holdAfterCombat`, `backgroundTexture`, `borderStyle`,
`borderColor`, `borderOpacity`, `borderSize`, `sizeMode`, `width`, `height`,
`strata`. Defaults draw the timer exactly as before. `outlineStyle = "auto"`
follows the older `outline` switch until a style is picked; picking one also
sets `outline`. The retired `format` key (brackets before v2) stays in older
profiles and is not read. `Init.lua` `CheckProfile` validates every key; the
v2 styling reset (Shared/Profiles/StyleReset.lua) is unchanged.

## APIs

All already used by the addon: `GetTime`, `UnitAffectingCombat("player")`,
`PLAYER_REGEN_DISABLED`/`ENABLED`, `FontString:SetFont`, `SetShadowColor`,
`SetShadowOffset`, `SetJustifyH`, `Frame:SetFrameStrata`, `C_Timer.After`
and `ColorPickerFrame:SetupColorPickerAndShow`. Plain frames only.

## Manual checks

| Check | Navigation | Action | Required state | Confirmation |
| --- | --- | --- | --- | --- |
| CT1 Unchanged look | `/ptg` → sidebar **Combat Timer** (enabled) | Look at the preview, then fight once | First login after updating, never customised | The timer looks as before: white MM:SS on the dark translucent box with a thin edge |
| CT2 Tabs and preview | `/ptg` → sidebar **Combat Timer** | Click **General**, **Text**, **Frame**; on **Text** change **Size** and **Text Color** | Out of combat | Each tab shows only its sections; the preview changes as each value changes |
| CT3 Formats and label | **General** tab → **Time** section | Pick each **Time Format**; set **Label** to **Custom Text**, type a word in **Label Text** and press Enter; set **Brackets** to **Square** | Out of combat | The preview reads e.g. `Pull [01:24.0]`; the on-screen timer uses the same text in the next fight, with tenths updating smoothly |
| CT4 Out of combat | **General** → **Out of Combat**; **Text** → **Text Color** | Set **Out of Combat Shows** to **Last Fight's Time**, tick **Use Out of Combat Color**, pick a color; set **Keep After Combat** to 5 with **Combat visibility** on **Only in Combat**; fight once | Ordinary combat | After the fight the last time stays for about 5 seconds in the out-of-combat color, then hides; **Out of Combat Sample** shows that look in the preview |
| CT5 Frame | **Frame** tab | Change **Background Texture**, **Border Style**, **Frame Size** to fixed with **Width** 250, **Frame Strata** to **High** | Out of combat | The timer draws the chosen texture and border at the new size above other Medium-layer frames |
| CT6 Reset and Layout | **Frame** → **Reset** → **Reset Appearance**; then Edit Mode, click the timer | Reset; in Edit Mode set Text size to 150% | Out of combat | Reset restores the original look and keeps the position; Text size scales the page's Size |
| CT7 Combat refusal | `/ptg` → **Combat Timer** | Enter combat | In combat | Settings close; nothing changes size mid-fight |

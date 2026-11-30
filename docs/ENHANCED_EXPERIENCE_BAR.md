# Experience Bar

Forever only; opt-in tenth module. Open `/ptg`, expand **Questing & Leveling**,
then select **Experience Bar**. Uses the addon's shared **Edit Mode**
workspace for its owned frame. Existing modules, settings and stock XP UI stay intact.

## Owner acceptance and merge closeout — 2026-11-07

Owner accepted the current feature and requested merging PR #13 to main after
local testing/refinements, including the provider-choice controls. Earlier
pending statements below retain the bounded test contracts and historical
observations; they do not negate this merge authorization. Broad reward accuracy,
all provider versions, combat coverage and screenshots are not established by
that feedback. Current static checks passed at 100 Lua / 175 packaged files;
no release publication or SavedVariables changes are part of this merge.

## Behavior

- **XP Bar Choice → Choose Your XP Bar → Use PTG Only** enables PTG and hides
  detected Blizzard/Ellesmere XP displays. **Use Existing Bar** hides PTG and
  returns display control to their owners. **Hide Blizzard XP Bar** and **Hide
  Ellesmere XP Bar** can be set separately while using PTG. Both default off.
  **Hide Ellesmere XP Bar** appears only while EllesmereUIActionBars is loaded.
  The bar always hides at maximum level (there is no switch for it; an old saved
  Hide at Maximum Level value is no longer read). Unrelated suites are left
  alone, with their own settings used to enable/disable their bars. No automatic
  popup or external SavedVariables edits. Disable PTG to release its hides.

- **Colors → Rested XP Overlay Color → Pick** and **Quest Log XP Overlay Color →
  Pick** customize the forecast tints independently. These stay available with
  **Use Native XP Colors** enabled; that toggle only governs the normal/rested
  XP fill. Existing custom rested tint is retained when splitting the setting.

- **Bar Texture** offers Flat, Blizzard XP, Blizzard Status Bar and registered
  SharedMedia textures, with flat fallback if unavailable. Normal purple/rested blue is the default;
  disable **Use Native XP Colors** to customize/tint the XP fill.
- Current XP fills the full height. Independent forecasts start at its edge:
  rested bonus pool and total quest log XP as full-height tints, with priority
  **current XP > rested XP > quest log XP**. Quest tint is clipped out of the
  rested span, so translucent colors do not mix. A quest forecast entirely inside
  rested coverage is hidden, while its text still reports the full total.
  **Rested Overlay Opacity** and **Quest Overlay Opacity** independently reach
  100% opaque; each tint fades against the bar background. Both forecast endpoints
  still measure from current XP (they are not added together). Forecasts clip at the next-level edge;
  labels retain full percentages of the current level requirement, even above
  100%. Rested XP is not added to or multiplied into quest rewards.
- All quests are deduplicated by ID and included regardless of completion.
  **Quest Log XP Format** offers Percent, XP Amount, or Percent and XP Amount.
  Missing/restricted rewards are not invented. Outside combat, collapsed headers
  are temporarily expanded for a bounded scan and restored in reverse order;
  original selected quest is restored if changed. Layout signatures suppress
  scans from our own header notifications. Quest add/remove/turn-in, level changes
  and reward-data events invalidate the cache. Combat defers header expansion;
  a partial total displays `Quest log >=... (incomplete)` until the OOC refresh.
  Server-side bonuses and next-level reward scaling may differ from the estimate.
- XP/log data refresh on relevant events; no quest polling. One one-second ticker
  updates only session text. Disable removes events and cancels the ticker.
- Session time and XP/hr start when the bar is turned on, include idle time and
  exclude earlier XP. One-level rollover includes the previous level remainder;
  missing/multiple-level gaps mark rate `~`. **Reset Session** starts over.
- The session survives `/reload` and a logout of up to 30 minutes (2026-11-28).
  `PLAYER_LOGOUT` (fired for both) saves elapsed time, XP gained, the `~` flag,
  the last XP reading and `GetServerTime()` per character in
  `PTGToolsDB.experienceSessions[characterKey].session`, outside profiles (the
  Cooldown Profits precedent): profiles, exports and imports never carry it.
  On load the session continues if that save is at most 30 minutes old; time
  logged out is not counted, and XP gained since the save is added with the
  rollover rules above. Older saves start a new session. Turning the bar off
  removes the saved session. Each character has its own.
- Session information is two texts (2026-11-28; placed separately since
  2026-11-29). **Show time this level**: the class icon
  (`|A:classicon-<class>|a`, else `UI-Classes-Circles` with
  `CLASS_ICON_TCOORDS`, else none) and `Time this level: 02:14:05`
  (`1d 03:12:44` past a day; `--:--:--` until known). **Show session
  progress** / **Show XP per hour**: `Session: 00:42:10 - 6000 XP/hr`. A text
  hides when its switches are off; the ticker stops when all three are off.
- Time this level comes only from `TIME_PLAYED_MSG` (`timePlayedThisLevel`),
  from any requester: the player's `/played`, Class Training's ding timer or
  another addon. It counts up from `GetTime()`, restarts at zero on
  `PLAYER_LEVEL_UP` and is saved at logout beside the session
  (`.level = {level, seconds, savedAt}`); /played does not run while logged
  out, so a saved value for the current level is reused after reload or login
  (a reload's few loading seconds are not added). The bar calls
  `RequestTimePlayed` itself at most once per UI session, 10 seconds after it
  starts or on `PLAYER_ENTERING_WORLD`, only when nothing is known for this
  level and no request was seen (`hooksecurefunc("RequestTimePlayed")`, counted
  only while the bar is on). That request prints the usual two `/played` chat
  lines; they are not hidden, because replacing `ChatFrameUtil.DisplayTimePlayed`
  would taint the chat frame.
- **Bar → Bar Look** (2026-11-28): **Play The Game** (default, the bar
  styled in Layout, unchanged) or **Blizzard**, which follows Forever's own
  experience bar (`Blizzard_StatusTrackingBar`, Camelot constants and Mainline
  templates, `forever` branch):
  - its own height (`blizzardHeight`, 12-80, default Blizzard's 17 px
    container; 2026-11-29). Above 17 px the bar rectangle, rested forecast,
    dividers, rested marker and frame art grow vertically by height / 17
    (widths and the bar text's size are unchanged), so the art stretches
    taller. Your width and Layout's Scale/Opacity still apply. The Style
    card's **Height** row edits this height while the look is Blizzard and
    the Play The Game height otherwise; each look keeps its own;
  - bar rectangle at (1, 2), width - 3 by 14 px, on
    `UI-HUD-ExperienceBar-Background`; fill `UI-HUD-ExperienceBar-Fill-Experience`
    / `-Fill-Rested` (by `GetRestState`), tinted only with **Use Native XP
    Colors** off;
  - rested forecast on `UI-HUD-ExperienceBar-Fill-Prediction`, 11 px tall from
    the bar's bottom, untinted; the quest forecast is the same art desaturated
    and tinted with the quest colour and opacity;
  - `UI-HUD-ExperienceBar-Frame` behind the bar rectangle, reaching 1.5 px past
    its ends (where its rounded caps meet the bar's rounded ends without a
    gap) and 0.5 px above and below, so a slim
    border wraps the whole bar at any width and height (the bar covers the art's middle); hidden with Layout's
    **Background**. (2026-11-29: it was width x atlas width / 1192, which
    Forever's narrower reported atlas width left short of the bar's ends;
    stretched over the 17 px container it drew a thick rim);
  - 19 `ui-hud-experiencebar-divider` dividers (3x10) at width / 20 steps,
    rounded to whole pixels (Blizzard uses `PixelUtil.SetPoint`);
  - rested marker `UI-HUD-ExperienceBar-Frame-Pip` (10x14) centred on the
    forecast's end, shown only between 1% and 99% of the bar, like Blizzard's
    `hideAtBarEdge`, and only with **Rested overlay** on;
  - bar text in `TextStatusBarText`'s font (Friz Quadrata 10, outlined, white),
    1 px up, scaled by Layout's Text size, while the Style card's **Bar text →
    Blizzard text** is on (default); off, the bar text uses its own font, size,
    outline and colour. Its place still follows **Bar text → Position**. Text
    stays always shown with the same switches (Blizzard shows its text on
    mouseover). Texts above or below the bar keep clear of the frame art (they
    start past the part of it that reaches beyond the container).
  - Each atlas is checked with `C_Texture.GetAtlasInfo`; a missing one falls back
    to the flat texture (dividers become dark 75% lines). No gain flare or
    level-up animation. Atlas names, sizes, segments and font are from source;
    how the frame art looks at other widths needs native confirmation.
- Text places and styling (2026-11-29), on the bar's **Layout** Style card
  (settings page **Bar** → **Size, Look & Text** → **Customize Bar** opens it).
  Groups, only the first open at first:
  - **Bar:** **Look**, **Width**, **Height** (the current look's own
    height), **Texture** (Play The Game Tools Default, Flat, Blizzard
    experience bar, Blizzard status bar, SharedMedia bars).
  - **Bar colours:** **Blizzard colours**, **XP colour**, **Rested colour**,
    **Rested overlay**, **Rested opacity**, **Quest overlay**, **Quest
    opacity**, **Background colour**, **Border colour**.
  - **Bar text**, **Session text**, **Time this level**, each with
    **Position** (Inside / Above / Below, each left, centre or right), **X
    offset**, **Y offset**, **Font**, **Size**, **Outline**, **Colour**,
    **Opacity**; **Bar text** also has **Blizzard text**.
  - Defaults: bar text inside at the left; session text under the bar at the
    left; time this level on the same line at the right. Inside texts are as
    wide as the bar (4 px in from its edge) and justified to their side;
    outside texts size to their content, 3 px from the bar's edge.
  - Session text and time this level at the same Above or Below place stack:
    time this level nearer the bar, session beyond it.
  - The card's **Reset** returns all of these to their defaults (with Scale,
    Opacity, Text size, Background and position). The page's switches are not
    part of it, and neither is the look (**Look** on the card and **Bar Look**
    on the page edit the same choice).
  - Saved as `textPosition`/`textX`/`textOffset` (bar text Y),
    `sessionPosition`/`sessionX`/`sessionY`, `levelPosition`/`levelX`/`levelY`
    and the `level*` font keys, which start as a copy of the session text's
    font, size, outline, colour and opacity. The earlier `align`,
    `sessionAlign`, `sessionAbove`, `sessionGap` and `sessionWidth` stay saved,
    unread. Bar and session dash/dot separators stay saved with no control.
  - Changing bar opacity does not fade any text.
- Width/height/scale, opacity, text offset, label visibility, colors and managed anchors/offsets are editable
  OOC. Normal play is position-locked; Edit Mode permits movement. Max-level hiding
  defaults on, with explicitly marked sample data in Preview/Edit Mode.

## API research and licensing

XP-bar coexistence adds `EnhancedExperienceBarVisibility.lua` (100 runtime Lua
chunks total). Current native status containers expose `bars[Experience]`,
`GetShownBar` and `UpdateShownState`; suppress a container only while it displays
XP, preserving reputation/honor selection and leaving the manager/event handlers
intact. Protected/forbidden frames are skipped. Inert `OnShow` hooks suppress
later owner refreshes only while opted in; disable/Existing releases control.
Restoration invokes the owner's normal visibility refresh OOC; combat-delayed
restoration runs on PLAYER_REGEN_ENABLED. Unavailable owners may require /reload.

Inspected installed **EllesmereUIActionBars 9.7.8**:
`EUI_ActionBars_DataBars.lua` (CreateDataBarFrame and `_updateFunc`) and
`EUI_ActionBars_XPBar.lua` (XP holder creation/style switching). Its shared
Blizzard-style switch also affects reputation/other data bars, so PTG does not
change it. The adapter targets only `EllesmereEAB_XPBar` and uses its owned
`_updateFunc` for restoration. Other versions may be unsupported; status reports
missing/protected/unsupported targets. `EllesmereUIDataBars` XP/rep text blocks
and other suites are not modified. The parent license reserves all rights;
no Ellesmere implementation, assets or license material are copied/distributed.
This integration is independently written from the inspected frame contract.
Native hide/restore/layout/combat coexistence remains unconfirmed.

Native sources: [container ownership and refresh](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_StatusTrackingBar/Shared/StatusTrackingManager.lua),
[XP registration](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_StatusTrackingBar/Mainline/StatusTrackingManagerOverrides.lua).

Inspected current `forever` Blizzard UI source on 2026-11-07. Independent code;
no reference addon code/assets or Blizzard implementation bodies copied.
Existing project licenses/notices remain applicable.

- [Native XP bar](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_StatusTrackingBar/Shared/ExpBar.lua):
  `UnitXP`, `UnitXPMax`, `UnitLevel`, `GetXPExhaustion`, `GetRestState`,
  `IsXPUserDisabled`, effective-max-level check and XP/resting events.
- [Native texture overrides](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_StatusTrackingBar/Mainline/ExpBarOverrides.lua):
  `UI-HUD-ExperienceBar-Fill-Experience` / `UI-HUD-ExperienceBar-Fill-Rested`.
- [Quest log API](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua):
  `C_QuestLog.GetNumQuestLogEntries`, `GetInfo`, `GetSelectedQuest`, `SetSelectedQuest`;
  visible entry count. Native [quest log header handlers](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_UIPanels_Game/Vanilla/QuestLogFrame.lua)
  verify `ExpandQuestHeader(logIndex)` and `CollapseQuestHeader(logIndex)`.
- [Native QuestInfo](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_UIPanels_Game/Vanilla/QuestInfo.lua)
  retains the reward-XP API reference but suppresses its stock display.
  **Uncertainty:** full-log `GetQuestLogRewardXP(questID)` totals need native Forever confirmation;
  unavailable results visibly mark the total incomplete. Static checks do not
  prove availability, reward accuracy, level-up ordering or native rendering.

The local test setup uses the existing owner-authorized Forever addon junction.
Preserve it and SavedVariables. New TOC files may require a full client restart
if `/reload` does not discover them. This does not publish a release.

## Validation and exact native checks

> **v2 (current page):** sidebar **Questing & Leveling** → **Experience Bar**
> is one scroll. The header switch turns the module on or off. **Other XP
> Bars:** **Hide Blizzard XP Bar**, **Hide Ellesmere XP Bar** (only while
> Ellesmere's bars are loaded). **Bar:** **Bar Look** (**Play The Game** /
> **Blizzard**), **Show XP percent**, **Show XP
> amounts**, **Show rested XP**, **Show quest log XP**, **Rested overlay**,
> **Quest log overlay**. **Session Text:** **Show time this level**, **Show
> session progress**, **Show XP per hour**, **Session Tracking** → **Reset
> Session**. **Bar** → **Size, Look & Text** → **Customize Bar** opens
> **Layout** with the bar's Style card: **Scale**, **Opacity**, **Text size**,
> **Background**, then the **Bar**, **Bar colours**, **Bar text**, **Session
> text** and **Time this level** groups. Separators and the quest XP format
> stay saved with no control. Manual checks for v2:
>
> - **Navigation:** `/ptg` → **Questing & Leveling** → **Experience Bar** →
>   **Bar** → **Show XP percent** / **Show XP amounts** / **Show rested XP** /
>   **Show quest log XP** / **Rested overlay** / **Quest log overlay**;
>   **Action:** turn each off and back on; **Required state:** OOC, module on,
>   below max level with rested XP and quests; **Confirmation:** only that piece
>   of the bar hides and returns, and the choice persists after `/reload`.
> - **Navigation:** same page → **Session Text** → **Show session progress** /
>   **Show XP per hour**; **Action:** toggle each, earn XP; **Required state:**
>   OOC, module on; **Confirmation:** the session text shows or hides each part.
> - **Navigation:** same page → **Bar** → **Bar Look** → **Blizzard**, then
>   **Play The Game**; **Action:** pick each; **Required state:** OOC, module on,
>   below max level with rested XP; **Confirmation:** Blizzard shows the native
>   frame, 19 dividers, purple/blue fill, the rested forecast with its marker and
>   Blizzard's small outlined text at Blizzard's height; Play The Game returns
>   your previous bar exactly; the choice persists after `/reload`.
> - **Navigation:** same page → **Session Text** → **Show time this level**;
>   **Action:** turn it off and on, type `/played`, then level up once;
>   **Required state:** OOC, module on, below max level; **Confirmation:** your
>   class icon and `Time this level:` (under the bar at the right by default)
>   match the `/played` "Time played this level" line, count up each second,
>   restart at `00:00:00` on level-up, and hide with the switch while the
>   session text stays.
> - **Navigation:** none (the bar on screen); **Action:** earn XP for a few
>   minutes, `/reload`; then log out, wait under 30 minutes, log back in on the
>   same character; **Required state:** module on, below max level, **Show
>   session progress** and **Show XP per hour** on; **Confirmation:** after the
>   reload and the short logout, `Session:` continues from where it was (time
>   logged out not added), XP/hr is unchanged, and no extra `/played` lines
>   appear in chat.
> - **Navigation:** none; **Action:** log out for more than 30 minutes, log in;
>   **Required state:** module on; **Confirmation:** `Session: 00:00:00` and
>   `0 XP/hr`, while `Time this level:` still shows the saved time.
> - **Navigation:** `/ptg` header → **Layout** → click the Experience Bar →
>   **Scale** / **Opacity** / **Text size** / **Background**; **Action:** change
>   each, close Layout, `/reload`; **Required state:** OOC, module on;
>   **Confirmation:** the bar follows each value and keeps it after reload.
> - **Navigation:** same page → **Bar** → **Size, Look & Text** → **Customize
>   Bar**; **Action:** click it; **Required state:** OOC, module on;
>   **Confirmation:** Layout opens with the Experience Bar's Style card,
>   **Bar** group open.
> - **Navigation:** Style card → **Bar** → **Width** / **Height** / **Texture**,
>   then **Bar colours** → each colour and opacity; **Action:** change each;
>   **Required state:** OOC, **Look** Play The Game; **Confirmation:** the bar
>   resizes and recolours live and keeps it after `/reload`.
> - **Navigation:** Style card → **Bar** → **Look** → **Blizzard**, then
>   **Height**; **Action:** drag it up to about 30, then back to 17;
>   **Required state:** OOC, module on, below max level with rested XP;
>   **Confirmation:** the bar, its frame art, dividers, rested forecast and
>   marker grow taller together and return to Blizzard's size at 17; texts
>   under the bar move down to stay clear; switching **Look** back to Play
>   The Game shows that look's own height.
> - **Navigation:** none (the bar on screen); **Action:** look; **Required
>   state:** module on, all session switches on, text places never changed on
>   the card; **Confirmation:** bar text inside at the left; `Session: … - …
>   XP/hr` under the bar at the left; class icon and `Time this level:` on the
>   same line at the right.
> - **Navigation:** Style card → **Bar text** / **Session text** / **Time this
>   level** → **Position**, **X offset**, **Y offset**, **Font**, **Size**,
>   **Outline**, **Colour**, **Opacity**; **Action:** change each; then set
>   **Session text** and **Time this level** both to **Below, left**;
>   **Required state:** OOC, module on; **Confirmation:** only that text
>   changes; the two at one place stack (time this level nearer the bar).
> - **Navigation:** Style card → **Bar** → **Look** → **Blizzard**, then **Bar
>   text** → **Blizzard text** off and on; **Action:** toggle; **Required
>   state:** OOC; **Confirmation:** on, Blizzard's small outlined white text;
>   off, the bar text's own font, size and colour. Texts under the bar sit
>   clear of the frame art.
> - **Navigation:** Style card → **Reset**; **Action:** click; **Required
>   state:** OOC; **Confirmation:** size, texture, colours and all three texts
>   return to the defaults above; page switches and the look are unchanged.
>
> The numbered checks below describe the earlier layout; their Bar Appearance,
> Bar Texture, font and Colors paths no longer exist.


Run `python tests/enhanced_experience_bar.py` (also smoke),
`python tests/enhanced_experience_visibility.py` for provider choice/restoration,
`python tests/campfire_editmode.py`, `python tests/camp_contributions_startup.py`,
`python tests/dungeon_loot_standalone.py`, `python tests/loot_sparkles.py` and
`python tools/build_release.py`. Native acceptance and screenshots remain pending.

Owner reports the initial bar works with no errors. The screenshot confirms its
initial display, but does not establish reward totals or revised behavior. This
follow-up changes overlays, all-log scanning, texture selection and separate text;
those revisions need the native checks below.

Owner subsequently reports the XP bar looks good. Independent overlay color
pickers are the next scoped revision and still need native confirmation.

2026-11-07: all six listed validation commands passed locally, including smoke
and the deterministic release build (99 Lua / 174 packaged files). These are
Lua 5.1 mock/static results; no in-game acceptance is claimed.

1. **Navigation:** Chat input → `/reload`, then `/ptg` → Play The Game Tools →
   Questing & Leveling → Experience Bar → General →
   Enable Experience Bar; **Action:** reload and enable on a leveling
   character; **Required state:** OOC with feature branch installed;
   **Confirmation:** bar shows current XP %, rested % and total quest log XP without
   errors. This revision uses existing runtime files; `/reload` loads it.
2. **Navigation:** Native Quest Log → zone headers, then Play The Game Tools →
   Questing & Leveling → Experience Bar → Bar Appearance → Forecasts;
   **Action:** accept an unfinished quest, collapse headers, complete it, then
   turn it in; **Required state:** OOC, below max level; **Confirmation:** total
   includes its reward before completion, does not double-count completion,
   and drops on turn-in as XP rises. Header collapse and selected quest remain
   unchanged after scanning. Compare the sum with each quest's native reward.
3. **Navigation:** Play The Game Tools → Questing & Leveling → Experience Bar
   → Layout → Rested Overlay Opacity / Quest Overlay Opacity; **Action:** tune each, toggle Show Rested Overlay
   and Show Quest Overlay separately; **Required state:** OOC, rested pool and
   quests available; **Confirmation:** current XP has priority, then rested,
   then quest tint only beyond the rested endpoint. No color blending between
   forecasts, no split lanes, and no change to the total quest XP label.
4. **Navigation:** Play The Game Tools → Questing & Leveling → Experience Bar
   → Bar Appearance → Bar Texture, then Bar Text / Session Text / Colors;
   **Action:** choose Flat, Blizzard XP, Blizzard Status Bar and an installed
   SharedMedia texture; independently change Bar Font / Session Font, text colors,
   sizes, outlines, alignment and separators; disable
   Use Native XP Colors to customize XP colors; **Required state:** OOC;
   **Confirmation:** immediate readable updates; enabling native colors restores
   blue/purple. Bar text edits do not alter session text. No pipe separators/errors.
   Bar Text → Quest Log XP Format shows Percent, XP Amount or both as selected.
5. **Navigation:** Play The Game Tools → header → Edit Mode → Experience Bar
   handle; **Action:** drag, exit with Escape, `/reload`; **Required state:** OOC,
   feature enabled; **Confirmation:** PREVIEW while editing; saved appearance and
   position persist, normal play locks movement. This is the addon's workspace,
   not Blizzard's Edit Mode menu.
6. **Navigation:** Play The Game Tools → Questing & Leveling → Experience Bar
   → Session Text → Session Tracking → Reset Session; **Action:** reset, earn XP,
   wait and cross a level; **Required state:** leveling character, reset OOC;
   **Confirmation:** session clock/XP/hr update with no rollover spike. `/reload`
   resets counters while retaining appearance/position.
7. **Navigation:** Play The Game Tools → Questing & Leveling → Experience Bar
   → General → Enable Experience Bar; **Action:** disable/re-enable
   after a combat/XP gain check; **Required state:** settings OOC;
   **Confirmation:** combat XP updates without blocked-action errors, disable
   hides the bar, re-enable starts a fresh session and other features still work.

8. **Navigation:** Play The Game Tools → Questing & Leveling → Experience Bar
   → Colors → Rested XP Overlay Color / Quest Log XP Overlay Color → Pick;
   **Action:** choose distinct colors, then `/reload`; **Required state:** OOC,
   overlays enabled with rested XP and quest log rewards (or Preview enabled);
   **Confirmation:** only the selected overlay tint changes, both colors persist,
   and Use Native XP Colors can remain enabled for the main fill.

9. **Navigation:** Play The Game Tools → Questing & Leveling → Experience Bar
   → XP Bar Choice → Choose Your XP Bar → Use PTG Only;
   **Action:** click Use PTG Only, then gain XP; **Required state:** OOC for the
   choice, leveling character with native/Ellesmere XP visible beforehand;
   **Confirmation:** PTG stays visible, detected duplicate XP bars hide and stay
   hidden after XP refresh; native reputation/other suite bars remain available.
10. **Navigation:** Play The Game Tools → Questing & Leveling → Experience Bar
    → XP Bar Choice → Hide Blizzard XP Bar / Hide Ellesmere XP Bar;
    **Action:** toggle each separately, then choose Choose Your XP Bar → Use
    Existing Bar; **Required state:** OOC; **Confirmation:** individual hides are
    independent, Existing hides PTG and the owners decide their normal visibility.
    Toggle General → Enable Experience Bar off to verify restoration
    on disable. No external addon settings are reset.
11. **Navigation:** Play The Game Tools → Questing & Leveling → Experience Bar
    → Other XP Bars; **Action:** inspect the switches with EllesmereUIActionBars
    enabled, then disabled at character selection and logged in again;
    **Required state:** OOC; **Confirmation:** Hide Blizzard XP Bar is always
    there, Hide Ellesmere XP Bar only while EllesmereUIActionBars is loaded, and
    no Detected XP Bars row or Hide at Maximum Level switch appears.
12. **Navigation:** the on-screen Experience Bar; **Action:** reach maximum level
    (or log in a max-level character) with the module on; **Required state:** any;
    **Confirmation:** the bar hides itself; Preview and Edit Mode still show the
    sample bar.

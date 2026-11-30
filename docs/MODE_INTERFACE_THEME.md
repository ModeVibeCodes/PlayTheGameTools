# mode interface theme

> **Retired** in the sidebar regroup: Settings offers Blizzard and Modern only. A
> profile saved on mode opens in Blizzard and keeps "mode" in SavedVariables.
> Some mode art (logo, heading line) is shared by every theme and stays. This
> page is kept as history. See [SETTINGS_SIDEBAR.md](SETTINGS_SIDEBAR.md).

> **v2 window shell:** the header now holds only the brand, **Layout** and
> **X**; search heads the sidebar; the sidebar is one A–Z module list with
> **Settings** pinned at the bottom; a pending reload shows as a banner with
> **Reload now** above the page. Notes below about header Reload/Profile/search,
> category headings, nested rows and the 240-unit sidebar describe the earlier
> shell. See [DEVELOPMENT.md](DEVELOPMENT.md) and the
> [v2 window checks](../TESTING.md#v2-settings-window).
>
> **v2 Settings page:** the old Global Settings page is now **Settings**, pinned
> at the bottom of the sidebar: one scroll of **Appearance** (**Theme** cards
> Modern / Blizzard / mode, **Class colors**), **Game** (**Fast loot**, **Hide red
> error text**, **Camera distance**), **Profile** (**Active profile**, **Manage**)
> and **About**. The Global Font, Global Texture and Global Border pickers, the
> Auto Loot switch and the Optimizations tab are gone: the configuration window
> uses its theme's own font and materials, and displays use the built-in font,
> surface and thin edge, scaled by each display's Layout Style card. Since the
> v2 styling reset, displays have no per-display font, texture or border
> choices either ([GLOBAL_SETTINGS.md](GLOBAL_SETTINGS.md)).

## Module layout rollout — November 10

Campfire Monitor's design is owner-accepted. PR #26 now applies its layout pattern
to the other module settings **within Mode only**. Existing themes, gameplay
displays, settings and profile data remain unchanged. Settings (then Global
Settings) kept its existing navigation. See the [page map and exact native checks](MODE_MODULE_LAYOUTS.md).
Broad native acceptance is pending before considering other themes.

Forever only, experimental and opt-in. Open `/ptg` → **Settings** →
**Appearance** → **Theme** → the **mode** card, then **Reload now** in the
banner above the page, OOC.
Blizzard is the default for new profiles; a saved choice is never changed. Modern and Blizzard retain their palettes and layouts.
The selected theme uses the existing profile setting and reload flow; no settings
are reset or migrated. Theme changes affect configuration surfaces only.

## November 10 page-material experiment

The follow-up branch `codex/mode-page-material-refinement` starts the next round
of page-layout work with a material-only change. Mode's page area uses a dedicated
**#2A2A2A** tint (previously #303030), closer to the unchanged **#232323** sidebar.
Existing panel/control colors, typography, navigation and module layout remain.
The original Figma surface and sheen stay in place. One static abstract detail
layer, generated in Figma at [node 24:31](https://www.figma.com/design/8ZPSZPK4eJ4ocvy7CA2HpO?node-id=24-31),
adds soft diagonal planes and fine grain at **18% opacity** below all controls.
It is rendered once across the page area, without slicing, animation or polling.
No texture choice overrides this interface material (Global Texture is gone). Modern, Blizzard and
module/feature displays retain their existing appearance.

This prototype reuses the existing Figma materials as its base. Figma's layout
editing MCP tool is capped on the Starter plan; its separate image-generation
tool successfully created the new source. No composed-preview or Figma token
updates are claimed. Source, conversion and hashes are in `design/mode/README.md`.
One 512×512 RGBA runtime TGA is added; source artwork stays outside the package.
If the client cannot discover that file, the overlay stays transparent and the
darker base remains usable. Start with `/reload` OOC; native fit remains pending.

**Navigation:** PTG Tools → Questing & Leveling → · Class Training → General.
**Action:** `/reload`, reopen the page, inspect the background and switch between
General and Level Up Window, then reopen Settings → Appearance.
**Required state:** OOC, Interface Theme set to **mode**.
**Confirmation:** page area is slightly darker with faint abstract detail, all
text/controls remain clear and operable, and the existing sidebar/control colors
are unchanged. This is a native visual check; static tests do not establish fit.

## Existing interface baseline

PR #26's next step pilots consistent rounded element/settings tabs on Campfire
Monitor. Text always occupies the same second-level tab, with compact paired
controls and search-aware routing. No settings are removed and other pages/themes
keep their layouts. [Exact pilot paths and limits](CAMPFIRE_MONITOR.md#mode-layout-pilot--november-10).
The preceding material pass received positive owner feedback; this layout still
requires native review before it is adapted elsewhere.

The revised mode palette uses neutral graphite **#2B2B2B**, labels **#B3B3B3**,
headings/body text **#D4D4D4**, and cyan **#00F0FF** for selected/hovered text and
selection lines. Related surfaces use neutral gray steps with equal RGB channels;
there is no blue tint in body material. Original Figma satin gradients and soft
10px corner silhouettes replace flat default surfaces. Cyan etched lines denote
selection. Only text lights on hover; whole-row/button glow washes are removed.
Disabled controls remain inactive and unlit.
The outer window and module-page perimeter outlines are removed; control outlines
and row separators remain. Button backgrounds are inset one unit, and checkbox/
toggle tracks are inset one unit inside their outer border geometry. Checked
fills and circular thumbs have room inside the outer shape rather than sharing
its edge pixels. Native feedback showed the previous hollow border still looked
clipped when filled. Small controls now draw a solid rounded backing beneath the
same inset interior and thumb, all on one frame. Off/on changes the interior color,
not its dimensions or silhouette. After positive owner feedback on containment,
the rim is reduced from two units to one and uses charcoal **#2B2B2B** in both
states. This thinner/darker refinement awaits native review. No new assets are needed.
Checkboxes now use dedicated rounded silhouettes. On/off switches have capsule
tracks and circular thumbs; their click handlers, hit targets and state remain
unchanged. Buttons, including header controls, Collapse and Refresh, use dedicated
rounded control art rather than scaling the larger panel corners.
Native screenshots exposed square small controls in the preceding revision.
Checkbox runtime art is now 32×32 (the original Figma source is 24×24), and both
checkboxes and switches use complete alpha sprites without texture slicing.
Fresh file paths prevent reusing old cached images. No border choice replaces
these small silhouettes with rectangular frames (Global Border is gone). If a new small-control file is unavailable, the already bundled
circular thumb supplies a rounded fallback instead of a solid square. The new
native result remains pending owner confirmation.

Lato Regular/Bold, selected from Figma's font catalog, is the mode configuration
font; Modern and Blizzard use the stock game font. There is no Global Font,
Global Texture or Global Border picker any more: saved `globalMedia` values stay
in SavedVariables, unread. Mode's window, page panels and configuration popups
always use their original theme material and sheen. Modern keeps its flat
surfaces and Blizzard keeps its native popup background. Gameplay functions and
state meanings are unchanged.

The sidebar lists every populated category expanded by default each UI session.
Bold gray category headings are plain text click targets: clicking collapses/expands
their children without selecting a different page or toggling a module. Children
use an indented `·` prefix and single-line type. Child inset is 16 UI units; the
navigation width is restored to 240 and each child measures the selected font,
reducing its size only when needed to fit the available width. Word wrapping is
disabled. Class icons remain available. Selection lines follow
the measured text and alignment, fading toward the right; they no longer center
under the entire clickable row. Internal section tabs share that line instead
of drawing a second underline.
Disclosure state survives unrelated page navigation and closing/reopening the
window within the session. Direct module/search navigation expands its category.
The sidebar scrolls when needed. The redundant category tab strip above module
pages is hidden only in mode, recovering space; internal module section tabs,
enable switches, search, previews, Edit Mode and settings controls are retained.
The navigation column is 240 UI units wide; module page rows have
12-unit inner padding to clear their borders. The visible scroll thumb is 2 units
wide while its existing hit target stays unchanged. Descriptor copy is darker
than body text (#A0A0A0 versus #D4D4D4). Separators remain 1 unit high with beveled
ends. The header separator and the navigation/content vertical separator are hidden.

The existing search field remains in the mode header. **Profile: <active name>**
is immediately left of the rightmost **X** button; only its profile name uses cyan. It opens **Global
Settings → Profiles** through the existing page/tab engine without mutating a
profile. The cyan mode window title is **PTG Tools**, preceded by the owner's supplied
logo with its navy background removed. Addon metadata and other themes keep the
existing Play The Game Tools name.
Search's left edge is anchored to the same content-left coordinate as the module
page title. The clear header drag region and off-screen recovery reserve account
for that position. The profile caption and cyan name are measured and centered
as one group, with a 132–196-unit button width and matching header-control space.
Close remains far right.

Numeric value inputs and plain slider value labels are centered. Slider thumbs
retain their 10×20-unit size and use an existing rounded full sprite; parsing,
limits, callbacks and native slider interaction are unchanged. This correction
changes Lua/layout only and adds no new runtime assets.

## Design reference

[Editable Figma preview](https://www.figma.com/design/8ZPSZPK4eJ4ocvy7CA2HpO?node-id=2-21)
uses the runtime palette, editable local components and **Lato Regular/Bold**.
The screenshots supplied by the owner informed hierarchy,
spacing and neutral surfaces; no reference-addon code or assets were copied.
The preview is a design reference, not an in-game screenshot. Client text
measurement, font selection, clipping and native rendering still need review.
The latest rounded-control/line assets were authored and exported in Figma, but
the Starter plan tool-call limit prevented updating the composed preview for this
last refinement. Its composition therefore reflects the previous revision.

Original surface, border and selection exports are retained under `design/mode/`.
`python tools/build_mode_textures.py` (Pillow) converts their RGBA pixels unchanged
to uncompressed 32-bit TGAs. Source nodes, export details and licenses are in
[asset provenance](../design/mode/README.md). No screenshot is used as runtime art.

## Validation and local testing

Run `python tests/mode_assets.py`, `python tests/mode_theme.py`, `python tests/smoke.py`,
`python tests/global_settings.py`, `python tests/edit_mode.py` and
`python tools/build_release.py`. The theme suite checks all module page routes,
disclosure, header search/profile routing, font overrides, missing-art fallback,
preference preservation, selected/hover/disabled lighting, reload combat guards
and restoration of both existing themes. Asset checks cover neutral pixels,
transparent corners, border transparency, selection hue and packaged font license.
Static/mock checks
do not establish native visual or gameplay acceptance.

This revision edits existing Lua files and adds thirteen TGAs plus two licensed TTFs;
there are no new Lua files or TOC entries. Try `/reload` OOC first. If the running
client cannot discover a new asset/font (missing-texture warning, missing art or
fallback font), one full client restart may be needed; do not close it routinely
for ordinary Lua/layout changes. In the existing desktop Forever test setup,
the owner-approved AddOns junction points to the standalone public checkout.
Use the feature branch there for local `/reload` testing, preserving the junction
and SavedVariables. The isolated PR checkout alone is not the live source.
No release publication or automatic theme activation is included.

1. **Navigation:** Play The Game Tools → Settings → Appearance → Theme → mode;
   **Action:** open `/ptg`, select the **mode** card, then click **Reload now** in the banner;
   **Required state:** OOC, feature branch available through the existing test installation;
   **Confirmation:** reopening `/ptg` shows neutral graphite backgrounds, gray headings,
   readable gray text and all populated sidebar categories expanded.
2. **Navigation:** Play The Game Tools → Timers → · Combat Timer;
   **Action:** select **· Combat Timer**, then click **Timers** twice;
   **Required state:** OOC; **Confirmation:** first click hides only that category's
   children, second restores them; Combat Timer's current page, settings and enable
   state remain unchanged. Internal section tabs still work; the duplicate
   category strip above the page is absent.
3. **Navigation:** Play The Game Tools → header → Search settings...;
   **Action:** collapse **Timers**, search **Combat Timer**, then click its result;
   **Required state:** OOC; **Confirmation:** Timers expands and Combat Timer opens;
   the selected child retains a cyan selection line after mouse leave; only text
   lights during hover, without a row-wide glow. Hover other clickable controls,
   visit populated categories and scroll the sidebar; labels remain readable and
   disabled controls stay inactive. Check your usual module controls/Preview/Edit
   Mode for unchanged behavior and report errors, clipped labels or missing controls.
4. **Navigation:** Play The Game Tools → Settings → Appearance → Theme → Modern / Blizzard;
   **Action:** select either existing theme card and click **Reload now** in the banner;
   **Required state:** OOC; **Confirmation:** its original palette, selected-category
   sidebar expansion and top category tabs return; settings and positions persist.
5. **Navigation:** Play The Game Tools → Settings → Profile → Active profile;
   **Action:** read the selected name without changing it; **Required state:** OOC;
   **Confirmation:** the active profile is shown; no profile change occurs from
   opening the page. (The header Profile button is gone since the v2 shell.)
6. **Navigation:** PTG Tools → Settings → Appearance;
   **Action:** scroll the section; **Required state:** OOC, theme **mode**;
   **Confirmation:** only **Theme** and **Class colors** are listed (no Global
   Font, Global Texture or Global Border); the window shows Lato type and the
   authored graphite satin/soft corners.
7. **Navigation:** PTG Tools → Settings → Appearance / Profile;
   **Action:** hover the **Modern**, **Blizzard** and **mode** cards without
   changing the theme, and scroll to **Profile**; **Required state:** OOC;
   **Confirmation:** a single fading line sits directly under selected text,
   buttons have rounded corners, rows stay inside their borders, and the thinner
   scroll indicator works. Logo/title sit at upper left in cyan; **X** is far right
   and **Profile: <active name>** is immediately left with only its name cyan.
   Neither removed separator is visible.
8. **Navigation:** PTG Tools → Settings → Game → Fast loot;
   **Action:** hover the switch and inspect its shape without changing the value;
   **Required state:** OOC; **Confirmation:** capsule track and circular thumb,
   unchanged saved state and normal text-only hover. (Auto Loot and the
   Optimizations tab are gone; the game's own Auto Loot option is the player's.)
9. **Navigation:** PTG Tools → Timers → · Combat Timer → header's unlabeled module
   enable switch (beside **Enabled** / **Disabled**);
   **Action:** inspect/hover without changing the current state; **Required state:**
   OOC; **Confirmation:** capsule track and circular thumb, unchanged enabled state
   and no clipping. Report any remaining clipped page and UI/font scale.
10. **Navigation:** PTG Tools → Questing & Leveling → · Gameplay Enhancements → Loot Sparkles → Options → Enable Loot Sparkles;
    **Action:** inspect the checkbox without changing its value;
    **Required state:** OOC after `/reload` with this revision;
    **Confirmation:** rounded corners rather than the reported solid square,
    with the same saved checked/unchecked state.
11. **Navigation:** PTG Tools → Questing & Leveling → · Gameplay Enhancements / · Experience Bar;
    **Action:** inspect both sidebar entries, then click each;
    **Required state:** OOC; **Confirmation:** each name stays on one line and
    opens the same page. Long names may use a slightly smaller selected font.
12. **Navigation:** PTG Tools → Questing & Leveling → · Class Training → General;
    **Action:** inspect the page title, header switch and **Level Up Window**
    checkbox without changing its value;
    **Required state:** OOC after `/reload`; **Confirmation:** no page perimeter
    line crosses the title/controls, checked fills stay inside their outlines,
    and the search bar's left edge lines up with **Class Training**.
13. **Navigation:** PTG Tools → header → Profile: <active name>;
    **Action:** inspect the caption/name group, then click it;
    **Required state:** OOC; **Confirmation:** centered, proportionate text with
    only the name cyan, Close far right, and the existing Profiles page opens.
14. **Navigation:** PTG Tools → Settings → Game → Camera distance;
    **Action:** inspect the numeric field and slider thumb;
    **Required state:** OOC; **Confirmation:** centered value text and rounded
    thumb corners with the same thumb size; the current value is unchanged.
15. **Navigation:** PTG Tools → Questing & Leveling → · Class Training → General → Level Up Window;
    **Action:** note the original checkbox state, click twice to compare both
    states and restore it; inspect the page's enabled switch without changing it;
    **Required state:** OOC after `/reload`; **Confirmation:** the cyan interior
    replaces the same unfilled region and stays inside the larger rounded gray
    charcoal rim; the switch thumb remains contained and the original setting is restored.

16. **Navigation:** PTG Tools → Settings → Appearance;
    **Action:** inspect after `/reload`; open the **Manage** menu under Profile;
    **Required state:** OOC, theme **mode**; **Confirmation:** the original graphite
    window/page material and sheen remain, including dropdown/popup surfaces.
    Global Texture no longer exists, so no saved texture changes them.

On November 9 the owner accepted the current appearance and the (since removed) Global Texture
isolation and authorized PR #24's merge into main. This supersedes the pending
visual-review notes above; it is scoped cosmetic acceptance, not new module or
gameplay validation. Future refinements belong in a new PR. Record Forever build,
resolution, UI scale, font/media selections and screenshots for future fit reports.
Texture conversion retains exact Figma RGBA pixels; the owner logo is downsampled
separately for its 38-unit header presentation.

November 9 verification: all 33 regression scripts pass on the final revision,
including text alignment/resizing, inner padding, rounded control geometry,
profile-only accent text and asset transparency/fade checks. The deterministic
build passes at 116 Lua chunks / 215 package files. The header and body sheen
layers are static, neutral and non-interactive; there is no new polling.

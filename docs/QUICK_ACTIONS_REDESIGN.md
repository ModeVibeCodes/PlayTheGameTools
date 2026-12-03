# Quick Actions redesign (research and plan)

Status: implemented on this branch (all five phases), awaiting the owner's
in-game test before merge. Behaviour, saved settings and the in-game checks
are in [QUICK_ACTIONS.md](QUICK_ACTIONS.md). Defaults are the owner's saved
lab design; the owner's saved decisions chose: a Quick Actions page with the
look on it, Spin/Cascade style motion (the saved design uses Cascade, 320 ms),
toggle keybind with hold as an option, number keys, Escape and click-elsewhere
closing, fanning from edges, the key ring launcher, Open During Combat as an
option (off) and one shared icon size. After testing, the owner had the
experimental Forever radial border removed and the launcher set to a 1 px
edge. Keybind-only mode (hiding the launcher) is left for later.

The interactive design lab, the annotated screenshot and the full inventory are
in the plan artifact: https://claude.ai/artifact/QA67jAmTBwuEKKSPrEziAM

## Goals

- Keep the keyring idea: one launcher opens every action in a ring (or a
  storage-style drawer) around it. Every existing action keeps its behaviour.
- Solid, sleek icon borders with a soft hover/selection glow instead of the
  48-dot borders and the 720-dot track.
- Sharp, centred icons: whole-pixel sizes and positions, a crop per texture kind,
  and a real dice icon for Dungeon Loot.
- A keybind that opens the ring with an animation.
- A short, soft open and close animation.
- A settings page where players choose which icons show and in what order.

## Findings that shape the plan

- `InsecureActionButtonTemplate` in Forever does not inherit the secure frame
  template; its click runs only `if not InCombatLockdown()`
  (`Blizzard_FrameXML/SecureTemplates.xml`, forever branch, build 1.60.1). The
  ring and the profession icons are not protected, so they can be moved and
  animated at any time.
- Forever ships its own radial flyout (`Blizzard_GamepadActionBars/FlyoutRadial.lua`,
  `AllowLoadGameType: camelot`) with `gamepad-flyout-circular-*` and
  `gamepad-flyout-square-*` slot atlases. Each atlas must be checked in game with
  `C_Texture.GetAtlasInfo` before it is used, with the addon's own border as the
  fallback.
- Forever's bag bar uses the atlas `UI-HUD-ActionBar-Keyring-Small`, a candidate
  launcher icon.
- `Interface\Buttons\UI-GroupLoot-Dice-Up` is loot-roll button art, not an icon.
  `Interface\Icons\INV_Misc_Dice_01` / `_02` are full icons.
- Hold-to-open bindings work through `runOnUp="true"` and `keystate`, as
  Forever's own ping binding does. `SetOverrideBindingClick` is not allowed in
  combat.

## Phases

Each phase is one commit on this branch with its own tests and native checks.
Nothing merges to `main` until the owner has tested it in game.

1. **Look.** Disc-stack borders (border disc, dark inline disc, masked icon),
   pixel snapping, crop per texture kind, dice icon, launcher states, hairline
   ring from `Line` regions, softer backdrop, a dot on the icon whose window is
   open, a combat state, shorter tooltips.
2. **Motion.** An `OnUpdate` driver that moves icons along a polar path
   (spin open, bloom, cascade, fade, off). Combat and Edit Mode close instantly.
3. **Settings.** A Quick Actions page: Actions list (show/hide and order by
   action ID; professions by profession), keybind and behaviour, layout,
   appearance, animation. Saved under `modules.quickActions`. The old
   `shortcutSize` / `shortcutOpacity` keys stay in saved settings.
4. **Keybind.** `PTGTOOLS_QUICK_ACTIONS` in `Bindings.xml`, a shared
   `Shared/Kit/KeyBindingCapture.lua` taken from Dungeon Loot's capture (Dungeon Loot
   keeps its binding and behaviour), a Keybind row, and the key in the tooltip.
5. **Polish.** Escape and click-outside close, fanning into an arc near screen
   edges, optional number keys 1-9 while open.

## Affected addon files

`Modules/QuickActions/Driver.lua` (rework), `PlayTheGameTools_Options/Modules/QuickActions/Settings.lua` (new),
`Shared/Kit/KeyBindingCapture.lua` (new), `Bindings.xml`, `PlayTheGameTools.toc`,
`Media/Textures/QuickActions/Glow.tga` (new, made for the addon),
`Modules/DungeonLootShortcut.lua`, `Config/DungeonLoot.lua`,
`PlayTheGameTools_Options/Modules/ClassTraining/Settings.lua`, the four other action owners (small
changes), `Shared/Profiles/Validation.lua`, tests (`quick_actions.py`,
`quick_professions_ring.py`, `dungeon_loot_*.py` and new suites),
`docs/QUICK_ACTIONS.md` and both changelogs.

## Open decisions

Recorded in the artifact's Decisions section: settings home, where appearance
lives, default look and animation, keybind mode, number keys, close rules, edge
fanning, launcher icon, keybind-only mode, opening in combat, Forever radial art
and a shared ring icon size.

## Revision 2 (built 2026-11-29)

Built: the module is named **Quick Action Keyring** (IDs and saved data
unchanged), and the Guild icon shows the player's guild crest
(`C_GuildInfo.GetGuildTabardInfo`, as Forever's Guild micro button does) with
the Guild Tabard icon as fallback.

Decided in the plan artifact (connector Segmented Track in Obsidian, no
backdrop by default, everything else as recommended) and built:

- **Connector** replacing the gold hairline: split ring, chain links,
  segmented track, spokes, hanging jump rings or orbit, in steel, gunmetal,
  obsidian, mint or gold. Lines and arcs use `Line` regions; chain links and
  jump rings would use one small owned texture each, rotated with
  `Texture:SetRotation`.
- **Condensed page**: Keyring (visual editor), Keybind & behavior (one-row
  keybind, two-column switches), Look (Style preset, Connector, Connector
  color, collapsible Customize look), Motion (style, Fast/Normal/Relaxed,
  collapsible fine-tuning); Preview Keyring moves to the page header button.
  About 26 rows become 10 by default.
- **Nested keyrings**: a ring slot fans out a sub-ring on hover (about
  0.3 s; close after 0.5 s outside) or click, or replaces the main ring with a
  Back centre. One level deep. Professions become one auto-filled sub-ring;
  players can make custom rings.
- **Custom actions** through the action template's `spell`, `item`,
  `macro`/`macrotext` and `toy` types (Forever has no `mount` type: a mount
  slot casts its spell), added by drag-and-drop (`GetCursorInfo`) or a picker.
- Proposed saved data: `rings` (main plus named rings with `slots`),
  `subRingOpen`, `subRingStyle`; existing `order`/`hidden` adopted once.

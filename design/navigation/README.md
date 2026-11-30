# Settings sidebar design

Reference material for the settings window regroup (PR #64): the grouped
sidebar, Home, header search, Edit Mode and Optimizations. Implementation notes
and the in-game checklist are in [docs/SETTINGS_SIDEBAR.md](../../docs/SETTINGS_SIDEBAR.md).

## Files

- `sidebar-regroup-proposal.html`: the design proposal as last revised (round
  5): module review, groupings, the clickable window mock with every option
  (theme, selection look, branch lines, markers, page entrance, animations),
  the icon set, the gem socket, Home, motion and the research notes. Open it in
  a browser. It is a design mock drawn in HTML, not an in-game screenshot. The
  same page was also published as a private claude.ai artifact, "PTG Sidebar
  Regroup".
- `*.svg`: the icon sources (Home, Combat, Buffs & Reminders, Questing &
  Leveling, Professions, Utility, Settings, Search), original artwork on a
  20-unit grid with a 1.5-unit round stroke. No reference-addon or Blizzard art
  was copied.

`python tools/build_nav_textures.py` (Pillow) writes these SVG sources from the
path data it holds and rasterizes them, 4x supersampled, to white 32x32 RGBA
TGAs in `PlayTheGameTools/Media/Textures/Navigation/`. It also draws the fold
plus and the on/off socket (rim, well, gem, glint, glow). Branch lines are not
art: they are one-pixel colour textures drawn in `Config/Navigation.lua`. The
game tints every texture with SetVertexColor.

## Decisions

Owner decisions, in the order they were made (2026-11-30):

1. **Groups.** Combat; Buffs & Reminders (Buff Reminders, Campfire Monitor);
   Questing & Leveling; Professions; Utility (Guild joined it; a Social group
   was dropped). Optimizations was added to Utility for Fast loot, Hide red
   error text and Camera distance.
2. **Presentation.** An icon column: each group's icon and name flush left,
   module names indented, faint branch lines forking from the icon. A separate
   rail and a horizontal icon bar were tried in the mock and set aside.
3. **Home and Settings** sit with the group icons (Home at the top, a gear for
   Settings at the bottom). Search moved into the window header. The header
   button is Edit Mode again.
4. **Folding.** The faint plus (on the socket column) folds one group and
   spins; a group's name shows only that group, and clicking it again unfolds
   all. Picking a module never folds anything.
5. **State and selection.** Gem sockets for on/off; the open module's name lit,
   other on modules a step back, off modules muted; a gold path from the group
   icon to the open module. The text light sweep was mocked and dropped.
6. **Home** opens after an update, otherwise the last page used (remembered
   across reloads). About moved there; Font and Texture came back as display
   defaults on Settings; the mode theme was retired (Blizzard and Modern
   remain).
7. **Motion.** The page header leads each page in; branches draw out and pull
   back; everything answers a click, and Settings > Appearance > Animations
   turns it off.

## Fixes after the first in-game tests

- Home's Your modules card ran past the window: group names now sit above
  their chips, the left column is wider, What's new keeps three lines and the
  cards scroll if needed.
- Faint lines were rounded away below one pixel and the textured rounded
  corner looked heavier than the lines: lines are now exactly one physical
  pixel (PixelUtil.GetNearestPixelSize) and the elbow is drawn from lines,
  softened by one diagonal pixel.
- Lines are faint (Blizzard 0.24, Modern 0.10) and full strength (0.38, 0.16)
  in the active group.
- Overlapping translucent pieces made bright knots: pieces butt and never
  overlap. The trunk is centred under the icon and starts under its glyph.
- The centred trunk vanished with pixel snapping on: lines are drawn
  unsnapped, so a one-pixel line always covers one pixel. Branches are 65% of
  their first length (16.5 units).
- A faint branch notched the gold path: the trunk owns each junction pixel and
  branches start beside it.

# Settings sidebar art

Original artwork for the settings sidebar, drawn for this addon in the "PTG
Sidebar Regroup" design artifact: seven group/page icons on a 20-unit grid with
a 1.5-unit round stroke (Home, Combat, Buffs & Reminders, Questing & Leveling,
Professions, Utility, Settings) plus a search glyph. No reference-addon or
Blizzard art was copied.

`python tools/build_nav_textures.py` (Pillow) writes these SVG sources from the
path data it holds and rasterizes them, 4x supersampled, to white 32x32 RGBA
TGAs in `PlayTheGameTools/Media/Textures/Navigation/`. It also draws the fold
plus and the on/off socket (rim, well, gem, glint, glow). Branch lines are not
art: they are pixel-snapped colour textures drawn in Config/Navigation.lua. The game tints every texture with SetVertexColor.

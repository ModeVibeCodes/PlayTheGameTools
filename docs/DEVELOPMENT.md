# Development

Play The Game Tools is a WoW Forever addon in two folders: `PlayTheGameTools/`
(loaded at login) and its load-on-demand settings addon
`PlayTheGameTools_Options/`. How the code is organised, how a module is built
and which shared functions to use: [Architecture](ARCHITECTURE.md). Every
module: [Feature registry](FEATURE_REGISTRY.md).

## Build and test

```sh
python -m pip install lupa          # Python 3.12+
python tools/run_tests.py           # every test file, in parallel
python tests/smoke.py               # one file
python tools/build_release.py       # dist/PlayTheGameTools-<version>-forever.zip
```

- The tests load the real TOCs under a Lua 5.1 WoW mock (`tests/harness.py`,
  `tests/wow_mock.lua`); `C_AddOns.LoadAddOn` runs the settings addon's files.
  They check behaviour in the mock only: native combat safety, secure buttons,
  API availability, text fit and rendering need checks in game (each feature
  doc and [TESTING.md](../TESTING.md)).
- `tests/api_snapshot.py` compares every public name with
  `tests/api_snapshot.json`; after an intended change run
  `python tests/api_snapshot.py --update` and commit the list.
- `tests/structure.py` checks the layer rules and lists files over 400 lines.
- Shared test setup goes in a `tests/*_fixture.py` module; the runner skips
  fixtures and `harness.py`.
- The builder reads both TOCs and module manifests, checks Forever identity,
  matching versions and that every file loads exactly once, and writes a
  deterministic ZIP with both folders and a SHA-256 checksum under ignored
  `dist/`. It has no network, install or publish step; when the same version's
  output differs, keep the previous artifact elsewhere or bump the version.
  Publishing is the tag-triggered workflow in [RELEASING.md](RELEASING.md).
- `Bindings.xml` is loaded by WoW without a TOC entry; the builder validates
  and packages it. Changing it needs a client restart.

Data and art generators (each documents its sources): `tools/build_city_labels.py`
(Map Labels data), `tools/index_installed_media.py` (`Shared/Media/MediaCatalog.lua`),
`tools/build_nav_textures.py` (sidebar icons), `tools/build_global_media.py`
(SharedMedia textures), `tools/build_mode_textures.py` (settings header logo),
`tools/build_threat_textures.py` (Threat Meter screen-edge glow).

## Testing in game

Install both folders into a separate Forever installation with WoW closed,
from the built ZIP, and keep your own SavedVariables. To test a checkout
directly, link both addon folders into `Interface/AddOns` (a junction or
symbolic link each for `PlayTheGameTools` and `PlayTheGameTools_Options`).
New or moved files need a full client restart; edits to existing files load
on `/reload`. Never point a live installation at Retail.

## Rules

- Forever only. Use APIs documented in Blizzard's Forever UI source
  (Gethe/wow-ui-source, `forever` branch) and record them in the feature doc
  and [API_COMPATIBILITY.md](API_COMPATIBILITY.md).
- Never reset or migrate saved settings without an explicit plan; unknown keys
  stay in place. Module IDs, `PTGToolsDB`/`ModeToolsDB`, `/ptg`, frame names,
  the binding, media paths and the profile format are compatibility
  identifiers.
- Keep combat-sensitive work out of combat (secure frames, layout), check game
  values with `addon.Core.IsPublic`, and avoid polling.
- One feature per branch and pull request; the PR lists the in-game checks
  with exact control labels.

Issues should include the Forever build, addon version, class and level, exact
steps and the error text, without account data or personal paths.

# Contributing to Play The Game Tools

This standalone repository contains the **Forever edition only**. Make changes
here for guild collaboration. The initial import is an independent snapshot;
changes do not automatically synchronize with another repository or a live game.

1. Fork this public repository, clone your fork, and branch from `main`.
2. Use a focused branch, for example `feature/training-fix`. Keep one feature or
   fix per pull request and preserve working behavior and existing settings.
3. Read [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) first. The addon is
   `PlayTheGameTools/`: shared code in `Shared/`, each module in its own
   `Modules/<Name>/` folder (`<Name>.xml`, `Init.lua`, `Driver.lua`, ...),
   media in `Media/`. Settings pages live in the load-on-demand addon
   `PlayTheGameTools_Options/` (`Framework/`, `Modules/<Name>/Settings.lua`).
   A module's files are listed, in load order, in its `<Name>.xml`; the TOC
   lists `Shared/` files and one line per module XML. Keep
   `Shared/Runtime/Edition.lua` first and `Shared/Runtime/Boot.lua`/
   `ReleaseMetadata.lua` last.
4. Install Python 3.12+ and the test dependency: `python -m pip install lupa`.
   Run `python tests/smoke.py` and `python tools/build_release.py`.
   Run the whole `tests/` suite with `python tools/run_tests.py` (parallel;
   `-j 1` runs one file at a time, words select tests by file name).
   `tests/api_snapshot.py` compares the addon's public names with
   `tests/api_snapshot.json`; after an intended change, refresh it with
   `python tests/api_snapshot.py --update` and commit the new list.
   `tests/structure.py` counts gameplay code that reaches into the settings
   window; those counts may only go down.
5. Test a separate Forever installation with WoW closed while copying the built
   ZIP. Preserve your own SavedVariables. Never install into Retail or link your
   Git checkout into a live AddOns directory.
6. Open a pull request to `ModeVibeCodes/PlayTheGameTools:main`. Describe the
   problem, change, static results, actual native results and remaining unknowns.
   A maintainer reviews and merges it. Only the maintainer publishes releases,
   by pushing a version tag; see docs/RELEASING.md.

Forks and pull requests work without write access. Direct push access requires
the owner to invite your GitHub username separately. No collaborator credentials
or settings belong in the repository.

The `PlayTheGameTools` folder, `PTGToolsDB`, the `/ptg` command (the only slash command), frame names,
media paths and profile format are compatibility identifiers; do not rename them casually.
`ModeToolsDB` in the TOC exists only to adopt settings from the pre-rename folder. Do not migrate or reset users' settings without an explicit plan.

Use supported Forever client APIs, keep combat-sensitive operations guarded,
preserve module independence, and avoid unnecessary polling and protected-action
workarounds. Existing mock tests establish neither Blizzard support nor native
behavior. Use actual implemented UI paths and exact labels for manual tests.

Original code retains its MIT grant. Distributions containing the bundled Map
Labels Classic positions (CMaNGOS classic-db) are GPLv3; see
THIRD_PARTY_NOTICES.md and LICENSES/GPL-3.0.txt. Preserve
all third-party notices and artwork ownership.
Never copy reference-addon code or assets without reviewing their licenses.

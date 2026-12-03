# Maintainer task rules for AI assistants

Mode's own rules for AI-assisted work on Play The Game Tools. They are **not**
part of the contributor workflow: contributors follow [CONTRIBUTING.md](../../CONTRIBUTING.md)
and agents follow [AGENTS.md](../../AGENTS.md). Nothing loads this file
automatically; point an assistant at it when starting a task:

> Follow docs/maintainer/AI_TASK_RULES.md.

## 1. Every feature starts as research

Begin with research only; change no files.

- Use the web, open-source GitHub repositories and Mode's own repositories
  (ModeUI, ModeTools).
- Study other addons for ideas only. **Never copy their code or assets.**
- Before any implementation, write two inventories:
  - **Game files:** every Blizzard/Forever UI file, frame, API and event the
    change touches, with its path in Blizzard's Forever UI source
    (Gethe/wow-ui-source, `forever` branch).
  - **Play The Game Tools files:** every file the change touches in
    `PlayTheGameTools/`, `PlayTheGameTools_Options/`, `tests/`, `tools/` and
    `docs/`, including the TOCs and module manifests.

## 2. Design requests get an artifact first

If a request includes any design or visual element, build an artifact (a
mockup or page) for review first. Implement nothing until the design shown in
that artifact is agreed.

local _, addon = ...
-- Presentation only, after bootstrap definitions and before ADDON_LOADED.
-- Shown after the version in the login line (addon:BuildIdentification).
addon.developmentPhase = "Forever Beta"

-- Home > What's new: three plain lines about this release, written when a
-- release is cut, so the card fits beside the guild without scrolling. Each
-- line is a feature name and what changed for the player. The window opens
-- on Home once after the addon updates; CHANGELOG.md has the full notes.
addon.WHATS_NEW = {
    { "Settings", "modules are grouped, with Home, search in the header and Edit Mode." },
    { "Optimizations", "fast loot, quieter error text and camera distance have their own page." },
    { "Quick Action Keyring", "build up to 8 keyrings of your own, in a new Obsidian look." },
}

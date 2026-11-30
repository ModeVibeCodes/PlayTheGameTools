local _, addon = ...
-- Presentation only, after bootstrap definitions and before ADDON_LOADED.
if addon.Edition and addon.Edition.name == "Forever" then
    addon.developmentPhase = "Forever Beta"
end

-- Home > What's new: three to five plain lines about this release, written
-- when a release is cut. Each line is a feature name and what changed for
-- the player. The window opens on Home once after the addon updates.
addon.WHATS_NEW = {
    { "Settings", "modules are grouped, with Home, search in the header and Edit Mode." },
    { "Optimizations", "fast loot, quieter error text and camera distance have their own page." },
    { "Quick Action Keyring", "build up to 8 keyrings of your own, in a new Obsidian look." },
    { "Buff Reminders", "finds Forever's Well Fed foods in your bags again." },
    { "Dungeon Loot", "has been retired; its old settings are cleaned up." },
}

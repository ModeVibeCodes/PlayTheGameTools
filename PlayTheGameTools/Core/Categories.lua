local _, addon = ...
addon.categories, addon.categoryOrder = {}, {}

-- Categories group the settings sidebar: each one is a labelled group with an
-- icon, and its modules hang under it A to Z. Categories have no enable state
-- or lifecycle and are never saved, so a group can be renamed or reordered
-- without touching SavedVariables. icon names a Media texture
-- (Media/Textures/Navigation, built by tools/build_nav_textures.py).
function addon:RegisterCategory(id, definition)
    assert(not self.initialized, "Play The Game Tools: register categories before initialization.")
    assert(type(id) == "string" and id ~= "" and id ~= "dashboard" and id ~= "home" and not self.categories[id], "Play The Game Tools: unique category ID required.")
    assert(not self.modules or not self.modules[id], "Play The Game Tools: category/module IDs must be distinct.")
    assert(type(definition) == "table" and type(definition.title) == "string", "Play The Game Tools: category title required.")
    self.categories[id] = { id = id, title = definition.title, icon = definition.icon, modules = {} }
    self.categoryOrder[#self.categoryOrder + 1] = id
end

-- Sidebar order follows a play session: fighting, the buffs you keep up,
-- adventuring, crafting, then everyday tools.
addon:RegisterCategory("combat", { title = "Combat", icon = "NavCombat" })
addon:RegisterCategory("buffsReminders", { title = "Buffs & Reminders", icon = "NavBuffs" })
addon:RegisterCategory("questingLeveling", { title = "Questing & Leveling", icon = "NavQuest" })
addon:RegisterCategory("professions", { title = "Professions", icon = "NavProfessions" })
addon:RegisterCategory("utility", { title = "Utility", icon = "NavUtility" })

local _, addon = ...
local M = {title="Class Training", category="questingLeveling", defaultEnabled=true,
    configDescription="Browse your class training, upcoming levels and known ranks.",
    -- The page header button; the ability lists live in their own window.
    openLabel="Open Class Training"}
addon.ForeverClassTraining = M
addon:RegisterModule("foreverClassTraining", M)

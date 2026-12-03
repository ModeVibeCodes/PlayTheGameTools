local _, addon = ...
-- Deliberately separate settings: dormant Retail Automation opt-ins stay dormant.
local M = { title = "Automation", category = "utility", defaultEnabled = false }
addon.ForeverAutomation = M
addon:RegisterModule("foreverAutomation", M)

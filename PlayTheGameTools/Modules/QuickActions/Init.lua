local _,addon=...
if not addon.Edition or addon.Edition.name~="Forever" then return end
-- Quick Actions: one launcher opens every module's shortcut in a ring (or a
-- storage drawer) around it. Owning modules supply art and behaviour through
-- AddAction; this file owns placement, look, motion, the keybind and the
-- player's choices (Quick Actions page). Every ring frame is unprotected:
-- profession icons use InsecureActionButtonTemplate, which Forever does not
-- make secure (its click only runs out of combat), so the ring may move and
-- animate at any time. Frames are still only created outside combat.
local Q={title="Quick Action Keyring",category="utility",defaultEnabled=true,
    configDescription="One button opens your shortcuts in a ring, with keyrings of their own. Arrange the keyring, set the keybind, the look and the motion.",
    openLabel="Preview Keyring",actions={},count=0,visible={}}
addon.QuickActions=Q
addon:RegisterModule("quickActions",Q)
-- Saved settings check (Shared/Profiles/Validation.lua).
function Q.ValidateProfile(db,modules) Q.Initialize(db,modules) end

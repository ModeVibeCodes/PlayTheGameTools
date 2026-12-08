# Forever API compatibility notes

APIs the addon relies on whose Forever behaviour needed checking, with the
sources used. Feature-specific API notes live in each feature doc.

## Load-on-demand settings addon

`PlayTheGameTools_Options` is loaded by `Shared/Runtime/Settings.lua` with
`C_AddOns.LoadAddOn`, following Blizzard's own `AddOnUtil.LoadAddOn`
(`Blizzard_SharedXMLBase/AddOnUtil.lua`): `C_AddOns.GetAddOnEnableState(name)`
(0 = not enabled), `C_AddOns.EnableAddOn(name)` before loading and
`C_AddOns.DisableAddOn(name)` after, so a player's unticked choice is kept.
All four are in Forever's `Blizzard_APIDocumentationGenerated/AddOnsDocumentation.lua`
(Gethe/wow-ui-source, `forever` branch, 1.60.1), none is protected, and
`LoadAddOn` returns `loaded, reason`; the reason text is the client's
`ADDON_<reason>` string. The addon's files have run when `LoadAddOn` returns.
Blizzard ships 119 load-on-demand addons in Forever using `## LoadOnDemand: 1`,
`## Dependencies` and `## Group`. The settings addon is never loaded in combat
(requests wait for `PLAYER_REGEN_ENABLED`). Native load timing, the AddOns-list
entry and the unticked case need in-game confirmation.

## Media and settings

Disabled-provider media discovery uses C_AddOns.DoesAddOnExist plus supplied
C_UIFileAsset.IsKnownFile paths; it never loads/enables providers. The latter API
does not guarantee loose-file openability. WoW exposes no arbitrary addon-file
listing here: known-path metadata plus an account LSM registration cache provide
bounded discovery, with native rendering still pending. See [Global Settings](GLOBAL_SETTINGS.md).

Global Settings now includes standard Blizzard FontObject face changes (OOC), bundled LSM, account-wide profile selection, native CVar writes with accepted-value readback, UIParent scaling, UIErrorsFrame event ownership and generation-cancelled OOC loot-slot requests. Current Forever UI source, Naowh behavior/licensing, client range uncertainties and native gates are recorded in [Global Settings](GLOBAL_SETTINGS.md). Earlier addon-only/optional-library/no-game-font statements were superseded by the requested expansion.

## Combat Timer and Threat Meter appearance

`StatusBar:SetReverseFill` (`SimpleStatusBarAPIDocumentation.lua`) is in
Gethe/wow-ui-source `forever` and is called only when present. The Threat
Meter's screen flash no longer uses `SetGradient`: it draws the addon's own
soft edge texture (`Media/Textures/ThreatMeter/EdgeGlow.tga`) with
`SetTexCoord`, `SetBlendMode("BLEND")` and `SetVertexColor`. Its Warning Text
reads the 4th value of `UnitDetailedThreatSituation`, `rawPercentage`
(`UnitDocumentation.lua`, `forever`; Forever's own target-frame threat number
shows it). Like the other threat values it is secret when threat values are
restricted (`SecretWhenUnitThreatValuesRestricted`); a secret or 255 (the
cap) is left out.
Forever documents `C_Sound.PlaySound(soundKitID, uiSoundSubType, ...)`
(`SoundDocumentation.lua`), not Retail's channel name, and its own
`Blizzard_RaidWarning` calls `PlaySound(SOUNDKIT.RAID_WARNING)` without one, so
the Threat Meter's warning sound asks for "Master" first and falls back to the
plain call; there is no channel setting. Native sound, flash, Warning Text
numbers and fill direction need in-game confirmation. See [Threat Meter](THREAT_METER.md).

## Enhanced Experience Bar

Uses public player XP/rest state, quest log metadata and reward XP APIs behind
function/type/restriction checks. No combat target data, stock XP hooks or
protected frames. Full-log scans temporarily expand collapsed headers OOC and
restore header state/selection before returning. See
[the research and native validation contract](ENHANCED_EXPERIENCE_BAR.md#api-research-and-licensing).

Initial display is owner-reported working/no errors. Full-log totals, header
restoration and revised overlays/textures/text need native confirmation. Missing/
restricted rewards or combat-deferred hidden quests produce a visibly
incomplete estimate; unavailable XP hides the display. Shared Position Manager
owns movement. Static mocks do not establish native Blizzard support.

XP-provider visibility uses only inspected unprotected native XP containers and
the Ellesmere 9.7.8 XP holder. Native reputation/other data bars retain their
owner. No provider methods, events, settings or source files are replaced;
OnShow hooks are inert when released. Restore delegates to each owner's normal
update OOC (queued to regen if disabling in combat). Unsupported/protected frames
are skipped. Native coexistence and future Ellesmere versions require testing.

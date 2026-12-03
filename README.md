# Play The Game Tools

**By Mode and Prox** · WoW Forever · Release 0.4.1

Custom addon built for the Play The Game guild. It's a passion project, made
for fun. Type `/ptg` in game to open it.

## Install

Download `PlayTheGameTools-<version>-forever.zip` from this repository's
Releases page (GitHub's automatic source-code ZIP is not the addon). Close WoW
and extract it into your Forever client's `Interface/AddOns` folder. It holds
two folders, `PlayTheGameTools` and `PlayTheGameTools_Options`; keep both.
**PTG Options** is the settings window and only loads when you open it.

With WowUp: choose Forever, open Get Addons → Install from URL and use this
repository's URL. Use one addon manager for these folders, and keep your
SavedVariables when updating.

## Feedback

Message **Mode on Discord: NoJumperMike**. Include the addon version, what you
did, what happened and any Lua error text.

## Working on it

[CONTRIBUTING.md](CONTRIBUTING.md) covers branches and pull requests,
[docs/DEVELOPMENT.md](docs/DEVELOPMENT.md) tests and packaging, and
[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) how the code is organised and which
shared functions to use. [docs/FEATURE_REGISTRY.md](docs/FEATURE_REGISTRY.md)
lists every module.

## License

Original code is MIT ([LICENSE](LICENSE)). Map Labels bundles Efficient Games
data (CC BY 4.0) and CMaNGOS classic-db positions (GPL-3.0), so the packaged
addon is distributed under GPL-3.0; see
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) for every third-party notice.

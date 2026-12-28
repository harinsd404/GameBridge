# GameBridge 2.2.3 distribution notices

This release combines GameBridge with the Swift manager from [Proton-ish 1.0.87](https://github.com/MagnusPladsen/Proton-ish/tree/v1.0.87), a fork of [NotProton](https://github.com/NotProtonNot/NotProton). The combined application is distributed under the [GNU General Public License version 3](COPYING). It comes without warranty to the extent permitted by law. Separate components retain their respective copyright notices and license terms.

## Source and changes

- [GameBridge v2.2.3 source](https://github.com/somonox/GameBridge/tree/v2.2.3) contains the app, build scripts and source changes for this release. The release page has the corresponding source archive. See the developer section of [README.md](README.md) for build instructions.
- The modified manager uses a dedicated Steam copy, the GameBridge library and installer, and the GameBridge updater. The original Swift app sources, notices, and build and integration scripts are in `Contents/Resources/ProtonSource`. The adapter and build changes are in [Engine/ProtonKit.swift](Engine/ProtonKit.swift) and [Engine/proton.zsh](Engine/proton.zsh). The exact upstream archive is pinned by SHA-256 in that script. Changes for this release were made in December 2026.
- The independent Metal module is based on [DXMT 5c50790](https://github.com/gauthierpiarrette/dxmt/tree/5c50790b488334dc4ba300c2500ba4680315fa1c) under LGPL-2.1-or-later. Its source, build script, changes and license files are in `Contents/Resources/Metal/GameBridgeMetal-source.zip`. The app can use the original renderer without this module.
- [Sparkle 2.10.0](https://github.com/sparkle-project/Sparkle/releases/tag/2.10.0) is included under the MIT license. See `Contents/Resources/Sparkle-LICENSE`.
- The public DMG omits the Steam client, games, user data and the separate Wine runtime. When setup needs them, it downloads the original Steam installer from Valve and obtains the pinned Proton-ish components and Highball runtime from their respective release sources. Their separate terms continue to apply. The installer does not opt into the D3DMetal license.

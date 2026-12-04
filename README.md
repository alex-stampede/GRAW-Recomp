<h1 align="center">Ghost Recon Advanced Warfighter Recomp</h1>
<p align="center">
  <a href="https://github.com/alex-stampede/GRAW-Recomp/releases/latest"><img src="https://img.shields.io/github/v/release/alex-stampede/GRAW-Recomp?style=flat-square&amp;label=download&amp;color=72daca" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/renderer-Native%20Metal-142d3a?style=flat-square&amp;logo=apple&amp;logoColor=white" alt="Native Metal">
  <img src="https://img.shields.io/badge/status-experimental-e6b766?style=flat-square" alt="Experimental">
</p>
<p align="center"><strong>The Xbox 360 edition of Ghost Recon Advanced Warfighter, recompiled for Apple Silicon with a native Metal renderer.</strong><br>Bring your own disc. Play the single-player campaign and keep your saves when updating.</p>
<p align="center"><a href="https://github.com/alex-stampede/GRAW-Recomp/releases/latest"><strong>Download for Mac</strong></a> · <a href="#getting-started">Getting started</a> · <a href="#keyboard-controls">Keyboard controls</a> · <a href="#known-issues">Known issues</a> · <a href="#build-from-source">Build from source</a></p>

## Native Metal · 0.1.11

The macOS release includes the title screen, menus, and single-player campaign. It uses static PowerPC recompilation with ReXGlue and translates Xbox 360 GPU shaders to Metal. The launcher verifies your disc locally, shows preparation progress, and closes when you select **Play Game**.

On an **M4 Pro**, testing covered the main menu, the transition into the campaign, the Cross-Com video feed, the tactical map, and reloading a Training checkpoint. The title screen, main menu, and campaign loading screen were also checked in Spanish. [Test details](docs/MACOS_METAL.md#m4-pro-smoke-test)

> [!IMPORTANT]
> Supply your own compatible Xbox 360 ISO or extracted disc folder. The download contains the launcher and runtime. Your disc and game data are handled locally.

## Getting started

1. Download [GRAW-Recomp-macOS-arm64.zip](https://github.com/alex-stampede/GRAW-Recomp/releases/latest/download/GRAW-Recomp-macOS-arm64.zip).
2. Unzip it and move **GRAW Recomp.app** to **Applications**.
3. Open the launcher and choose **Seleccionar ISO o carpeta…**. Select your ISO or the root of your extracted disc.
4. Wait for verification and preparation to finish, then select **Play Game**.

| Requirement | Details |
| --- | --- |
| Mac | Apple Silicon / ARM64 |
| macOS | 15.0 or later |
| Game | Xbox 360 USA/Europe multilingual edition, Title ID `555307D5` |
| Storage | Space for the extracted disc when importing an ISO, plus shader cache and updates |

## Updates

The launcher checks GitHub automatically when it opens and offers to install a newer version when available. It verifies the signed release manifest and the downloaded ZIP before replacing the app. The launcher keeps your imported disc, saves, settings, and shader cache in Application Support.

If you installed a local build through 0.1.8, download the latest release once to join the GitHub update channel. [Latest release](https://github.com/alex-stampede/GRAW-Recomp/releases/latest)

## PC settings

Open **Ajustes PC** on the title screen or press **F10** (**Fn + F10** on some keyboards). The panel controls fullscreen or windowed mode, resolution, game language, and keyboard bindings. The panel switches immediately to your selected language (English, German, French, Spanish, or Italian). Use **Save and restart** in the panel to apply the language or resolution to the game itself. **Restaurar layout GRFS** restores the keyboard preset.

## Keyboard controls

The default layout emulates an Xbox controller. The game shows the original Xbox button prompts. Use the arrow keys to look around. Mouse look is off by default.

| Keyboard input | Xbox input |
| --- | --- |
| **W / A / S / D** | Left stick |
| **Arrow keys** | Right stick |
| **Space** or **;** | A |
| **Backspace** or **'** | B |
| **L / P** | X / Y |
| **Q** or **I** / **E** or **O** | Left / right trigger |
| **1 / 3** | Left / right bumper |
| **F / K** | Left / right stick click |
| **Shift + Arrow keys** | D-pad |
| **Enter** or **X** | Start |
| **Tab** or **Z** | Back |

## Known issues

- This is an experimental, ad-hoc signed macOS build. It has not been notarized.
- The public package contains the front end and campaign. Multiplayer and Instant Action are outside this release.
- Testing covered the Training checkpoint on an M4 Pro. Later missions and a full M3 compatibility pass are still pending. Performance can vary by scene.

## Build from source

The macOS build uses the pinned ReXGlue SDK, the Metal renderer used by GRFS Recomp, and your own compatible disc. The build guide covers dependencies, the menu and campaign targets, and how to run them locally. [macOS build guide](docs/MACOS_METAL.md)

For publishing updates, see the [release and signing guide](tools/mac-launcher/RELEASING.md). Run `python3 -I tools/audit_repo.py` before pushing source.

## Credits and licenses

- Red Storm Entertainment and Ubisoft Paris developed the original game.
- This macOS port builds on [Juansolo457/graw360-recomp](https://github.com/Juansolo457/graw360-recomp).
- The native Metal work and launcher take their technical baseline from [GRFS Recomp](https://github.com/alex-stampede/GRFS-Recomp) and [XeniOS](https://github.com/xenios-jp/XeniOS).
- Thanks to the [ReXGlue](https://github.com/rexglue/rexglue-sdk) and [Xenia](https://github.com/xenia-project/xenia) contributors.

This is an unofficial project. Ghost Recon is a trademark of Ubisoft Entertainment. See [NOTICE](NOTICE) and [LICENSES](LICENSES/) for licensing and attribution.

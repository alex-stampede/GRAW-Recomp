# GRAW on macOS ARM64

The initial target is the front end (`default.xex`) on Apple Silicon with the native Metal GPU plugin. The campaign is a separate host executable built from `Yeti_Final_Xenon.exe`. The two programs use the same game data, profile and shader-cache roots.

## GRFS Recomp as the technical baseline

Use the GRFS Recomp launcher, Metal runtime and release workflow as the first reference for macOS work. Compare the local GRFS 4.1.1 base and the updated 4.1.1 source before porting a change. Keep GRAW's pinned ReXGlue revision and game-specific fixes when adapting shared code.

| Area | GRFS approach to carry forward |
| --- | --- |
| Launcher and installation | Bundle all executable and Metal dependencies. Validate the user's ISO, show extraction progress, remember the installation and keep saves, cache and logs in Application Support. Test a ZIP extracted outside the build tree on a second Mac. |
| Releases | Use versioned builds, a replacement helper with a backup, and the signed update-manifest design when a GRAW feed and signing key are set up. The current candidate has local updates. |
| Input | Preserve the verified GRFS keyboard-only preset, including Q/E for triggers and the arrow keys for the right stick. Test both the front-end and campaign. |
| Metal performance | Use the updated GRFS renderer's 20-buffer pool, shader preparation and SDL presentation pacing as comparison points. Measure them independently in GRAW against the same Training checkpoint with cold and warm caches. |
| Regression checks | Check the menu, Campaign handoff, Cross-Com, tactical map and checkpoint reload after changes to the renderer or runtime. Record build, OS, hardware and the symptom or capture. |

## Build

Use the extracted USA/Europe Xbox 360 disc (title ID `555307D5`). Keep the data links in `port/assets` and the `port-yeti/assets` link to that directory. On the same volume, use hard links for `default.xex`, `Yeti_Final_Xenon.exe` and `GR3Xenon_Release.exe`. ReXGlue resolves symbolic links and requires the resulting executable path to sit under the manifest's game root. Hard links share the original file data.

Set `GRAW_METAL_SOURCE` to the local base `GRFS-Native-Metal` reference (the directory containing `compat.h`), and `GRAW_METAL_DEPENDENCIES` to the local XeniOS checkout used by that reference. The build uses the renderer sources and its generic Metal kernel headers, plus metal-cpp, stb and SPIRV-Cross from XeniOS. It compiles against the GRAW runtime from source. The GRFS launcher, runtime dylibs, generated game code and title-specific patches are outside this build.

```sh
tools/build-macos.sh menu
tools/build-macos.sh campaign
```

The script checks out ReXGlue at `bd833a2ab69d305f99ddf57418fc38ffec8af93d`, applies GRAW's two vector codegen fixes, the freed-page resolve and launch-path lifetime fixes, and the two upstream GRAW SPIR-V texture-fetch fixes. It then runs the generated-code audit. The Metal target compiles the patched shared-memory source from that checkout. The GRFS base's SPIR-V render-backend override and matching header provide the Metal MIN/MAX source-factor workaround. The SDK enables its Vulkan build option for shared shader infrastructure. GRAW selects the separate `metal` plugin at runtime.

## Run in a normal macOS desktop session

From the checkout root:

```sh
root="$PWD"
disc="$(cd .. && pwd)"
state="$HOME/Library/Application Support/GRAW Recomp/smoke-metal"
mkdir -p "$state"/logs "$state"/profile "$state"/cache
cd "$state"
"$root/port/out/build/mac-arm64-release/graw" \
  --gpu_plugin metal --no-fullscreen \
  --game_data_root "$disc" \
  --user_data_root "$state/profile" --cache_root "$state/cache" \
  --log_file "$state/logs/menu.log" --log_flush_interval 1
```

At runtime, pass the real extracted disc directory. Mounting the directory of asset symlinks made the front end request another launch of itself during startup. The build still uses the manifest's `assets` layout.

Check that the runtime loads `librexgpu-metal.dylib`, that the window displays the main menu, and that the menu responds to input. Select Campaign and confirm that `grawyeti` starts with the same profile and a new log. In the first mission, verify visible Cross-Com video, tactical-map markers and a checkpoint by reloading it. Use a desktop process with Metal device access for the visual test.

## M4 Pro smoke test

Both ARM64 executables and their Metal plugins built locally. With the same desktop configuration, the base Metal plugin rendered partial menu panels. After applying the two GRAW SPIR-V texture-fetch patches and starting with a clean shader cache, the main menu rendered with readable text and its background.

The scripted controller selected Campaign. The front end requested `Yeti_Final_Xenon.exe`, and the campaign child loaded the same local profile and initialized its own Metal device. A separate automation script in the child selected Normal and entered the US Army Training Camp. The capture shows the 3D scene, HUD and the Cross-Com pilot feed. The run created a `GRAW.sav` content file.

The tactical map opened with Back and displayed geometry, player position and the yellow objective marker. In a separate process, Load game found the named GRAW save. Selecting it enabled Play game, which loaded the starting Training checkpoint.

The local evidence is in the ignored `port/user-metal-campaign/` directory. `run-23.png` shows the main menu, `run-67.png` shows Training and Cross-Com, `reload-49.png` shows the tactical map, and `load-23.png` and `load-38.png` show the loaded campaign and the restarted checkpoint. The `logs/` folder contains the separate front-end, handoff and reload logs.

Training ran at roughly 23–25 FPS in the later smoke-test windows, with the renderer reporting waits for an in-flight uniform buffer. The test covered the starting Training checkpoint, and performance tuning and subsequent missions are outside this result.

## Portable launcher

The launcher reads its ARM64 executables and Metal libraries from its own app bundle. The local runtime requires macOS 15 or later. After building the menu and campaign, package them with:

```sh
tools/mac-launcher/package.sh "/path/to/GRAW Recomp.app" "/path/to/background.webp" "/path/to/icon.icns" 0.1.3 4
```

The launcher checks the user's USA/Europe ISO (555307D5) and prepares it in Application Support. An already extracted disc folder can be selected directly or reused from beside a matching ISO. The launcher remembers the verified folder on each Mac. The app bundle includes the launcher's artwork and built runtime. The ISO, extracted files, save profile and cache live outside it.

### Display and game session

Starting with version 0.1.5, Play Game opens the separate game app and closes the launcher. The launcher's ISO selection, preparation progress and local updater remain available before starting.

The front end shows **Ajustes PC** while the game displays **Press Start**. The button follows the guest splash screen as it opens and closes. F10 opens the same panel in the front end or campaign. The panel can save fullscreen, resolution, guest language and keyboard bindings in the shared profile's `pc-options.toml`. Fullscreen and keyboard changes can be applied when saved. Use **Guardar y reiniciar** to apply the guest resolution and language from startup. The pinned SDK patch makes `XGetLanguage` return the selected console language for both the front end and the campaign. The control tab restores the GRFS keyboard-only layout.

The game bundles advertise macOS Game Mode support and SDL uses native fullscreen Spaces. Use Control–Command–F or the macOS window controls to switch fullscreen during play.

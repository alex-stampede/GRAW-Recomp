#!/usr/bin/env bash
# Build a GRAW executable with the native Metal plugin on Apple Silicon.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
sdk="${GRAW_SDK_DIR:-$root/third_party/rexglue-sdk-bd833a2}"
revision=bd833a2ab69d305f99ddf57418fc38ffec8af93d
: "${GRAW_METAL_SOURCE:?Set GRAW_METAL_SOURCE to the local GRFS-Native-Metal reference}"
: "${GRAW_METAL_DEPENDENCIES:?Set GRAW_METAL_DEPENDENCIES to the local XeniOS checkout}"
if [[ "$(uname -sm)" != "Darwin arm64" ]]; then
  echo "Run this script on macOS ARM64." >&2
  exit 1
fi
case "${1:-menu}" in
  menu) project=port; target=graw; generated=default ;;
  campaign) project=port-yeti; target=grawyeti; generated=yeti_final_xenon ;;
  multiplayer) project=port-mp; target=grawmp; generated=gr3xenon_release ;;
  *) echo "Usage: $0 [menu|campaign|multiplayer]" >&2; exit 2 ;;
esac

if [[ ! -d "$sdk/.git" && ! -f "$sdk/.git" ]]; then
  git clone --filter=blob:none --no-tags --no-checkout https://github.com/rexglue/rexglue-sdk.git "$sdk"
  git -C "$sdk" fetch --no-tags origin tag v0.10.0
  git -C "$sdk" checkout --detach "$revision"
fi
if [[ "$(git -C "$sdk" rev-parse HEAD)" != "$revision" ]]; then
  echo "Expected the GRAW ReXGlue revision $revision at $sdk." >&2
  exit 1
fi
sdk="$(cd "$sdk" && pwd)"
for name in vpkd3d128-alias vexptefp-underflow freed-page-resolve launch-title-path \
            spirv-exp-adjust spirv-implicit-gradients user-language; do
  patch="$root/tools/patches/rexglue-bd833a2-$name.patch"
  if ! git -C "$sdk" apply --reverse --check "$patch" 2>/dev/null; then
    git -C "$sdk" apply "$patch"
  fi
done
git -C "$sdk" submodule update --init --recursive --depth 1 --jobs 8

cd "$root/$project"
preset=mac-arm64-release
args=(--preset "$preset" -DCMAKE_OSX_DEPLOYMENT_TARGET=15.0 "-DREXSDK_DIR=$sdk"
      "-DCPM_SOURCE_CACHE=$sdk/out/cpm"
      "-DGRAW_METAL_SOURCE=$GRAW_METAL_SOURCE"
      "-DGRAW_METAL_DEPENDENCIES=$GRAW_METAL_DEPENDENCIES")
jobs="${GRAW_BUILD_JOBS:-$(sysctl -n hw.logicalcpu)}"
cmake "${args[@]}"
cmake --build --preset "$preset" --parallel "$jobs" --target "${target}_codegen"
if ! python3 -I "$root/tools/check_vector_aliasing.py" "generated/$generated"; then
  "$sdk/out/mac-arm64/rexglue" codegen --ignore-stamp "$PWD/${target}_manifest.toml"
  python3 -I "$root/tools/check_vector_aliasing.py" "generated/$generated"
fi
cmake "${args[@]}"
cmake --build --preset "$preset" --parallel "$jobs" --target "$target"

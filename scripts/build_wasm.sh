#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="${BUILD_DIR:-${ROOT_DIR}/build-wasm}"
BUILD_TYPE="${BUILD_TYPE:-Release}"

if ! command -v emcc >/dev/null 2>&1 || ! command -v emcmake >/dev/null 2>&1; then
  EMSDK_CANDIDATE="${EMSDK:-$HOME/emsdk}"
  if [[ -f "${EMSDK_CANDIDATE}/emsdk_env.sh" ]]; then
    # shellcheck disable=SC1090
    source "${EMSDK_CANDIDATE}/emsdk_env.sh" >/dev/null
  fi
fi

"${ROOT_DIR}/scripts/check_wasm_prereqs.sh"

CMAKE_ARGS=(
  -S "${ROOT_DIR}"
  -B "${BUILD_DIR}"
  -DCMAKE_BUILD_TYPE="${BUILD_TYPE}"
  -DFLAPPY_BUILD_TESTS=OFF
  -DFLAPPY_ENABLE_ONNX=OFF
  -DFLAPPY_WASM_JS_POLICY=ON
)

if [[ -n "${RAYLIB_WASM_ROOT:-}" ]]; then
  CMAKE_ARGS+=(
    -DRAYLIB_INCLUDE_DIR="${RAYLIB_WASM_ROOT}/include"
    -DRAYLIB_LIBRARY="${RAYLIB_WASM_ROOT}/lib/libraylib.a"
  )
fi

echo "[INFO] Configuring WASM build in ${BUILD_DIR}"
emcmake cmake "${CMAKE_ARGS[@]}"

echo "[INFO] Building WASM target"
cmake --build "${BUILD_DIR}" -j

echo "[OK] WASM build complete."
echo "[INFO] Output: ${BUILD_DIR}/flappy-bird.html"

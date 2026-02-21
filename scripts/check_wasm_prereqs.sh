#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if ! command -v emcc >/dev/null 2>&1 || ! command -v emcmake >/dev/null 2>&1; then
  EMSDK_CANDIDATE="${EMSDK:-$HOME/emsdk}"
  if [[ -f "${EMSDK_CANDIDATE}/emsdk_env.sh" ]]; then
    # shellcheck disable=SC1090
    source "${EMSDK_CANDIDATE}/emsdk_env.sh" >/dev/null
  fi
fi

if ! command -v emcc >/dev/null 2>&1; then
  echo "[ERROR] emcc not found. Activate emsdk first." >&2
  exit 1
fi

if ! command -v emcmake >/dev/null 2>&1; then
  echo "[ERROR] emcmake not found. Activate emsdk first." >&2
  exit 1
fi

LOCAL_RAYLIB_WASM_ROOT="${ROOT_DIR}/.toolchains/raylib-wasm"

if [[ -z "${RAYLIB_WASM_ROOT:-}" ]]; then
  if [[ -f "${LOCAL_RAYLIB_WASM_ROOT}/include/raylib.h" && -f "${LOCAL_RAYLIB_WASM_ROOT}/lib/libraylib.a" ]]; then
    export RAYLIB_WASM_ROOT="${LOCAL_RAYLIB_WASM_ROOT}"
  fi
fi

if [[ -n "${RAYLIB_WASM_ROOT:-}" ]]; then
  if [[ ! -f "${RAYLIB_WASM_ROOT}/include/raylib.h" || ! -f "${RAYLIB_WASM_ROOT}/lib/libraylib.a" ]]; then
    echo "[ERROR] RAYLIB_WASM_ROOT is set but missing include/lib artifacts: ${RAYLIB_WASM_ROOT}" >&2
    exit 1
  fi
  echo "[OK] Using raylib wasm from RAYLIB_WASM_ROOT=${RAYLIB_WASM_ROOT}"
else
  echo "[ERROR] raylib wasm not found." >&2
  echo "[HINT] Expected either:" >&2
  echo "  1) export RAYLIB_WASM_ROOT=/path/to/raylib-wasm-prefix" >&2
  echo "  2) local prefix at ${LOCAL_RAYLIB_WASM_ROOT}" >&2
  echo "[HINT] Required files:" >&2
  echo "  - <prefix>/include/raylib.h" >&2
  echo "  - <prefix>/lib/libraylib.a" >&2
  echo "[HINT] Bootstrap command:" >&2
  echo "  ./scripts/setup_raylib_wasm.sh" >&2
  echo "[HINT] See README section: 'WASM v2 Build and Smoke' for setup commands." >&2
  exit 1
fi

echo "[OK] WASM prerequisites validated."

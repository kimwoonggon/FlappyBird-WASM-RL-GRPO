#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

RAYLIB_GIT_URL="${RAYLIB_GIT_URL:-https://github.com/raysan5/raylib.git}"
RAYLIB_REF="${RAYLIB_REF:-5.5}"
RAYLIB_SRC_DIR="${RAYLIB_SRC_DIR:-${ROOT_DIR}/.third_party/raylib}"
RAYLIB_BUILD_DIR="${RAYLIB_BUILD_DIR:-${RAYLIB_SRC_DIR}/build-wasm}"
RAYLIB_WASM_ROOT="${RAYLIB_WASM_ROOT:-${ROOT_DIR}/.toolchains/raylib-wasm}"

if ! command -v emcc >/dev/null 2>&1 || ! command -v emcmake >/dev/null 2>&1; then
  EMSDK_CANDIDATE="${EMSDK:-$HOME/emsdk}"
  if [[ -f "${EMSDK_CANDIDATE}/emsdk_env.sh" ]]; then
    # shellcheck disable=SC1090
    source "${EMSDK_CANDIDATE}/emsdk_env.sh" >/dev/null
  fi
fi

for cmd in git cmake emcc emcmake; do
  if ! command -v "${cmd}" >/dev/null 2>&1; then
    echo "[ERROR] ${cmd} not found. Install it first." >&2
    exit 1
  fi
done

if [[ ! -d "${RAYLIB_SRC_DIR}/.git" ]]; then
  echo "[INFO] Cloning raylib into ${RAYLIB_SRC_DIR}"
  mkdir -p "$(dirname "${RAYLIB_SRC_DIR}")"
  git clone "${RAYLIB_GIT_URL}" "${RAYLIB_SRC_DIR}"
fi

echo "[INFO] Preparing raylib source (${RAYLIB_REF})"
git -C "${RAYLIB_SRC_DIR}" fetch --tags origin
git -C "${RAYLIB_SRC_DIR}" checkout "${RAYLIB_REF}"

echo "[INFO] Configuring raylib wasm build"
emcmake cmake \
  -S "${RAYLIB_SRC_DIR}" \
  -B "${RAYLIB_BUILD_DIR}" \
  -DCMAKE_BUILD_TYPE=Release \
  -DPLATFORM=Web \
  -DBUILD_EXAMPLES=OFF \
  -DBUILD_GAMES=OFF \
  -DCMAKE_INSTALL_PREFIX="${RAYLIB_WASM_ROOT}"

echo "[INFO] Building raylib wasm static library"
cmake --build "${RAYLIB_BUILD_DIR}" -j

echo "[INFO] Installing to ${RAYLIB_WASM_ROOT}"
cmake --install "${RAYLIB_BUILD_DIR}"

if [[ ! -f "${RAYLIB_WASM_ROOT}/include/raylib.h" || ! -f "${RAYLIB_WASM_ROOT}/lib/libraylib.a" ]]; then
  echo "[ERROR] Setup completed but required files are missing in ${RAYLIB_WASM_ROOT}" >&2
  exit 1
fi

ENV_FILE="${ROOT_DIR}/.toolchains/raylib-wasm-env.sh"
cat >"${ENV_FILE}" <<EOF
#!/usr/bin/env bash
export RAYLIB_WASM_ROOT="${RAYLIB_WASM_ROOT}"
EOF
chmod +x "${ENV_FILE}"

echo "[OK] raylib wasm toolchain is ready."
echo "[NEXT] source \"${ENV_FILE}\""
echo "[NEXT] ./scripts/build_wasm.sh"

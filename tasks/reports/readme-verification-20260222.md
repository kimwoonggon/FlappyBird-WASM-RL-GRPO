# README Verification Report (2026-02-22)

Repository: `FlappyBird-WASM-RL-GRPO`

## Commands executed

1. `./scripts/setup_raylib_wasm.sh` -> PASS
2. `cmake -S . -B build-cmake -DCMAKE_BUILD_TYPE=Release -DFLAPPY_BUILD_TESTS=ON -DFLAPPY_ENABLE_ONNX=OFF` -> PASS
3. `cmake --build build-cmake -j` -> PASS
4. `ctest --test-dir build-cmake --output-on-failure` -> PASS
5. `./build-cmake/flappy-bird` (launch smoke: run + terminate) -> PASS
6. `cmake -S . -B build-cmake-onnx -DCMAKE_BUILD_TYPE=Release -DFLAPPY_BUILD_TESTS=ON -DFLAPPY_ENABLE_ONNX=ON` -> PASS
7. `cmake --build build-cmake-onnx -j` -> PASS
8. `ctest --test-dir build-cmake-onnx --output-on-failure` -> PASS
9. `source ./.toolchains/raylib-wasm-env.sh` -> PASS
10. `./scripts/check_wasm_prereqs.sh` -> PASS
11. `./scripts/build_wasm.sh` -> PASS
12. `./scripts/wasm_e2e_smoke.sh` -> PASS

## Notes

- `wasm_e2e_smoke` metrics: fps ~30, AI toggle ON/OFF OK, audio running, touch flap count increment OK.
- Optional command `./scripts/wasm_ai_stability.sh` was not run in full-duration mode due runtime length.

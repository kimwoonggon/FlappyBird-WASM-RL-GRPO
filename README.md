# FlappyBird-WASM-RL-GRPO

Flappy Bird implementation in C++/Raylib with RL policy inference and a validated WASM v2 browser path.

## Current Status

- Native C++ build and tests are passing.
- WASM v2 build and Chrome smoke are passing.
- Original control contract is preserved: `A` toggles AI ON/OFF in both native and WASM.
- Latest verification run: February 21, 2026.

## Gameplay

![Flappy gameplay](./flappybird-rl-grpo.gif)

### Controls

- `Space`: start game / flap
- `A`: toggle AI control ON/OFF (when model path is available)
- `Esc`: exit (native)
- Touch/click (WASM):
  - tap anywhere on canvas: same as `Space` (start/flap)
  - tap in-canvas `AI TOGGLE` button: same as `A`

## Key Features

- Classic Flappy Bird gameplay and physics
- Pixel-perfect collision detection
- AI policy inference from pretrained ONNX model
- AI decision debug visualization
- Browser-compatible WASM runtime with AI ON/OFF parity

## Dependencies

### Native

- CMake 3.20+
- C++20 compiler
- [Raylib](https://www.raylib.com/)
- [ONNX Runtime](https://onnxruntime.ai/) (optional when building with `FLAPPY_ENABLE_ONNX=ON`)

### WASM

- Emscripten (`emcc`, `emcmake`)
- WASM-built raylib prefix (`RAYLIB_WASM_ROOT`)
- `python3`, `node`, `npx` (for local serving and Playwright smoke)

## Native Build (CMake, recommended)

```bash
cmake -S . -B build-cmake -DCMAKE_BUILD_TYPE=Release -DFLAPPY_BUILD_TESTS=ON -DFLAPPY_ENABLE_ONNX=ON
cmake --build build-cmake -j
ctest --test-dir build-cmake --output-on-failure
./build-cmake/flappy-bird
```

If you do not have ONNX Runtime installed:

```bash
cmake -S . -B build-cmake -DCMAKE_BUILD_TYPE=Release -DFLAPPY_BUILD_TESTS=ON -DFLAPPY_ENABLE_ONNX=OFF
cmake --build build-cmake -j
```

## Runtime Backend Selection (Native)

`main()` reads:

- `FLAPPY_INFERENCE=auto|cpu|coreml`
- `FLAPPY_PREPROCESS=auto|cpu|shader`

Example:

```bash
FLAPPY_INFERENCE=cpu FLAPPY_PREPROCESS=shader ./build-cmake/flappy-bird
```

## WASM v2 Build and Smoke

Quick bootstrap (downloads/builds raylib wasm into this repo):

```bash
./scripts/setup_raylib_wasm.sh
source ./.toolchains/raylib-wasm-env.sh
```

1. Set `RAYLIB_WASM_ROOT` to your wasm raylib install prefix:

```bash
export RAYLIB_WASM_ROOT=/path/to/raylib-wasm-prefix
```

Expected files:

- `${RAYLIB_WASM_ROOT}/include/raylib.h`
- `${RAYLIB_WASM_ROOT}/lib/libraylib.a`

If you see:

```text
[ERROR] raylib wasm not found. Set RAYLIB_WASM_ROOT to a wasm-built raylib prefix.
```

use one of these fixes:

```bash
# A) Use repository-local prefix (recommended for reproducibility)
export RAYLIB_WASM_ROOT="$PWD/.toolchains/raylib-wasm"

# B) Use your global/custom raylib wasm install
export RAYLIB_WASM_ROOT="/absolute/path/to/raylib-wasm-prefix"
```

or run the repository bootstrap command:

```bash
./scripts/setup_raylib_wasm.sh
source ./.toolchains/raylib-wasm-env.sh
```

If you do not have a wasm-built raylib yet, build one locally:

```bash
git clone --depth=1 https://github.com/raysan5/raylib.git .third_party/raylib
emcmake cmake -S .third_party/raylib -B .third_party/raylib/build-wasm \
  -DPLATFORM=Web \
  -DBUILD_EXAMPLES=OFF \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX="$PWD/.toolchains/raylib-wasm"
cmake --build .third_party/raylib/build-wasm -j
cmake --install .third_party/raylib/build-wasm
export RAYLIB_WASM_ROOT="$PWD/.toolchains/raylib-wasm"
```

2. Build:

```bash
./scripts/check_wasm_prereqs.sh
./scripts/build_wasm.sh
```

3. Run Chrome smoke (canvas + start + AI ON/OFF assertions):

```bash
./scripts/wasm_e2e_smoke.sh
```

4. Run long stability session (optional, for leave-behind AI endurance checks):

```bash
# 1 hour with CPU throttling stress
DURATION_SEC=3600 CPU_THROTTLE=6 SAMPLE_MS=500 AUTO_RESTART=1 ./scripts/wasm_ai_stability.sh
```

5. Manual run (optional):

```bash
python3 -m http.server 8090 --bind 127.0.0.1 --directory build-wasm
# open http://127.0.0.1:8090/flappy-bird.html
```

## WASM Runtime Notes

- ONNX Web session uses `executionProviders: ["webgpu", "wasm"]` with automatic fallback.
- ONNX model is packaged in `flappy-bird.data` (Emscripten preload bundle), not embedded into `flappy-bird.wasm`.
- At runtime, model bytes are loaded from Emscripten MEMFS path `/trained_models/flappy_bird_rl.onnx`.
- Browser debug state is exposed via `window.__flappyDebug` for smoke checks.
- Browser audio starts after user interaction (`canvas` click/key), using `miniaudio.unlock()` path.
- Canvas CSS is constrained to keep native aspect ratio (`288:512`) instead of free-stretch scaling.
- Mobile/touch controls:
  - in-canvas `AI TOGGLE` and `FLAP` HUD buttons (rendered by raylib)
  - same input path works in native and WASM

## Native vs WASM Parity Snapshot

- Native render size: `288x512` (`src/app/Config.h` defaults).
- Pygame training env FPS contract: `30` (`train/flappy_bird_init_rewardset.py`, `self.fps = 30`, `clock.tick(self.fps)`).
- Raylib native FPS target: `30` (`src/app/Config.h`, `screen.fps = 30`).
- WASM internal canvas size: `288x512` (from `window.__flappyDebug.canvasWidth/Height`).
- WASM CSS display size example (smoke): `358.39x635.58`.
- Aspect ratio check (smoke): internal `0.5625`, CSS `0.5639` (no distortion regression).
- Audio state after input (smoke): `running`.
- FPS sample (smoke): `30` (timed to match the 30 FPS gameplay contract).

## How It Works (WASM + AI)

### 1. WASM runtime loop

- Native: `App::Run()` uses a standard while-loop.
- WASM: `App::Run()` hands control to `emscripten_set_main_loop_arg`, and `RunOneFrame()` is called by the browser frame loop.
- In each frame, the app does:
  1. input handling (`Space`, `A`)
  2. simulation update
  3. render
  4. publish debug snapshot (`window.__flappyDebug`)

### 2. AI input pipeline per frame

When AI is ON and a policy backend is available:

1. The current game scene is rendered to an off-screen target.
2. Preprocessing produces model-ready grayscale frames (target size `84x84`).
3. A 4-frame stack is maintained to provide temporal context.
4. The stacked tensor is flattened to model input (`1x4x84x84`).

This means AI does not use handcrafted game state only; it uses visual frame history.

### 3. Inference path in browser

- C++ calls the policy interface (`OnnxPolicy::Infer`).
- In WASM v2, a JS bridge calls async ORT-Web inference and awaits the result per decision tick (`window.__flappyInferAsync` path).
- ONNX Runtime Web loads the model from MEMFS and returns two probabilities:
  - index `0`: no flap
  - index `1`: flap
- C++ picks the action (argmax), applies flap when selected, and continues simulation.

If ORT-Web is unavailable, a deterministic fallback heuristic keeps runtime functional.
Transient inference issues reuse prior action tendency instead of random action jitter.

### 4. AI ON/OFF behavior

- `A` toggles AI ON/OFF immediately.
- Turning AI ON resets AI internal state (frame history/agent state warmup path).
- Turning AI OFF returns control to manual `Space` flap behavior.
- This contract is identical in native and WASM builds.

## Troubleshooting

- `raylib wasm not found`: set `RAYLIB_WASM_ROOT` correctly.
- Fresh clone path issue: if the repo moved, reset with `export RAYLIB_WASM_ROOT="$PWD/.toolchains/raylib-wasm"` (or your absolute prefix path).
- `Aborted(... emscripten_sleep ...)`: rebuild with current CMake scripts (includes async support).
- `window.__flappyDebug` missing in smoke: check for earlier runtime abort in browser console.
- ORT warning `Unknown CPU vendor` in headless Chromium is known and ignored by smoke harness.
- `webgpu` unavailable warning: expected in environments without WebGPU; runtime falls back to `wasm`.
- Multi-thread ORT requires cross-origin isolation headers; without those headers, ORT falls back to single-thread mode.

## Project Structure

- `src/`: game, app, AI, and rendering code
- `assets/`: sprites and audio
- `trained_models/`: pretrained ONNX model
- `scripts/`: wasm prereq/build/smoke scripts
- `web/`: Emscripten HTML shell and browser-side ORT runtime glue
- `tests/`: native test targets
- `tasks/`: planning, verification, and lessons logs

## AI Model Summary

The agent uses a pixel-based CNN policy trained on stacked grayscale frames (`84x84`, 4-frame stack). The implementation adapts GRPO-style training ideas instead of classic DQN/PPO-only flow.

## Credits

Inspired by the original Flappy Bird game created by Dong Nguyen and by:

- https://github.com/vietnh1009/Flappy-bird-deep-Q-learning-pytorch

## License

MIT License. See `LICENSE`.

Author: Kim woonggon

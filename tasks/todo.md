# Todo

- [x] Review ref1 codebase and build/dependency surface.
- [x] Evaluate proposal: migrate ref1 from native Raylib to Raylib+WASM delivery.
- [x] Phase A: prepare ref1 architecture for WASM-compatible build and runtime contracts.
- [x] Phase B: implement and validate WASM build pipeline for ref1.
- [x] Phase C: run Chrome smoke/e2e and document constraints.
- [x] WASM v2 track: keep AI capability in browser path while preserving original AI ON/OFF toggle behavior.

## Proposal Decision

- Verdict: Approve with staged execution.
- Reason: Ref1 is already Raylib C++, so rendering/gameplay migration risk is moderate; main risk is AI inference/runtime dependency migration to web.
- AI direction fixed by user: WASM v2 (AI-on-web required).

## Evidence Snapshot (ref1)

- Legacy state before migration: build was Makefile-only and macOS-oriented.
- AI path is tightly coupled to ONNX Runtime C++ API (`src/ai/OnnxPolicy.h`, `src/ai/OnnxPolicy.cpp`, `src/ai/OnnxPolicyProvider.cpp`).
- CoreML provider path is Apple-specific (`src/ai/OnnxPolicyProvider.cpp`).
- Legacy state before migration: no Emscripten/WASM build/e2e paths were detected.

## Required Migration/Technical Requirements for ref1

- [x] Add CMake-based native+WASM build flow.
- [x] Add Emscripten target settings for Raylib web build/link.
- [x] Add runtime web loop compatibility (`emscripten_set_main_loop` style path).
- [x] Add browser asset packaging/preload strategy for `assets/` and `trained_models/`.
- [x] Decouple AI policy interface from direct ONNX C++ include at app boundary.
- [x] Implement AI-on-web strategy (WASM v2): WASM-capable inference backend and parity checks.
- [x] Preserve original control contract: `A` key toggles AI ON/OFF in both native and WASM builds.
- [x] Add static server and MIME-safe serving flow for `.wasm`.
- [x] Add Playwright-based Chrome smoke tests (load/input/drag/audio/AI-mode behavior).
- [x] Add ref1-specific WASM troubleshooting/docs in README.

## Execution Plan (ref1)

- [x] Step 1: Introduce CMake targets for native build parity with legacy native behavior.
- [x] Step 2: Introduce compile-time platform abstraction for AI provider selection.
- [x] Step 3: Implement WASM build script (`scripts/build_wasm.sh`) + prereq checker.
- [x] Step 4: Implement browser smoke script (`scripts/wasm_e2e_smoke.sh`).
- [x] Step 5: Add parity checks for AI ON/OFF toggle behavior (`A` key) across native and WASM.
- [x] Step 6: Run native parity checks before enabling WASM sign-off.
- [x] Step 7: Run WASM Chrome smoke and capture report artifacts (including AI ON/OFF toggle assertions).

## Current Iteration (completed)

- [x] Add CMake-based build system for native + Emscripten targets.
- [x] Make ONNX policy compile portable with explicit backend mode selection macros.
- [x] Add WASM scripts: prereq check, build, and Chrome smoke (AI ON/OFF assertion included).
- [x] Add web debug state publication for deterministic e2e assertions.
- [x] Run native tests and WASM smoke for runnable evidence.
- [x] Apply C++ standards fixes in touched files where needed (warnings/const-correctness/clarity).

## Skill Integration Plan (.agents)

- [x] `coding-orchestrator`: plan/verify loop, maintain `tasks/todo.md` and `tasks/lessons.md`.
- [ ] `test-driven-development`: RED->GREEN->REFACTOR per feature slice (build, runtime, AI backend).
- [ ] `cpp-testing`: extend/refactor tests for native parity + wasm-specific regressions.
- [x] `discover-wasm`: keep task routing explicit for browser-target wasm decisions.
- [x] `cpp-wasm-engineer`: own Emscripten toolchain, flags, exports, hosting/e2e constraints.
- [x] `cpp-pro`: own C++ architecture changes (AI interface decoupling, platform adapters, perf-safe design).

## Verification Gate (ref1)

- [x] Native behavior parity with current ref1 runtime before WASM sign-off.
- [x] AI ON/OFF toggle parity preserved between native and WASM runtime.
- [x] WASM build reproducible on clean setup with documented prerequisites.
- [x] Chrome smoke passes with actionable logs and known-constraints section.

# Review

- Outcome: WASM v2 migration iteration completed with native tests passing and Chrome smoke passing, while preserving AI ON/OFF behavior parity.
- Evidence: `cmake --build build-cmake -j8` passed, `ctest --test-dir build-cmake --output-on-failure` passed, `./scripts/build_wasm.sh` passed, `./scripts/wasm_e2e_smoke.sh` passed with `[METRIC] wasm_smoke fps=29 policyReady=1 state_before=0 state_after=1` and `[METRIC] wasm_ai_toggle on=1 off=0`.
- Risks/Follow-ups: Browser-threaded ORT path (`numThreads>1`) requires cross-origin isolation headers for production deployment.

## Follow-up Verification (Audio/Aspect/FPS)

- Evidence: `./scripts/wasm_e2e_smoke.sh` passed with `[METRIC] wasm_smoke fps=29 policyReady=1 state_before=0 state_after=1`, `[METRIC] wasm_canvas internal=288x512 css=358.39x635.58 ratio_internal=0.5625 ratio_css=0.5639`, `[METRIC] wasm_audio state_after_input=running`, and `[METRIC] wasm_touch_flap count_before=1 count_after=2`.
- Outcome: WASM audio unlock path, aspect-ratio parity checks, touch controls (canvas/FLAP/AI button), FPS contract sync, and top-left FPS HUD overlay are validated.

## Follow-up Verification (AI Survivability Under CPU Limits)

- Evidence: CPU-throttled diagnostic run (`6x`, 30s) after policy-ready wait produced `[diag summary] max_score=19 gameovers=0`.
- Evidence: `DURATION_SEC=30 CPU_THROTTLE=6 SAMPLE_MS=350 AUTO_RESTART=1 MIN_MAX_SCORE=5 ./scripts/wasm_ai_stability.sh` passed with `[STABILITY] duration_sec=30.1 cpu_throttle=6 max_score=19 gameovers=0 ai_on_samples=84 playing_samples=84`.
- Outcome: AI no longer collapses immediately under constrained CPU when model-ready gating and awaited inference path are used.

## Follow-up Verification (In-canvas Controls)

- Evidence: `cmake --build build-cmake -j` passed after adding native raylib HUD button input/render paths.
- Evidence: `RAYLIB_WASM_ROOT=/Users/wgkim/Downloads/understanding-slam-raylib-wasm/.toolchains/raylib-wasm ./scripts/build_wasm.sh` passed after removing HTML overlay controls and switching to canvas-embedded button routing.
- Evidence: `RAYLIB_WASM_ROOT=/Users/wgkim/Downloads/understanding-slam-raylib-wasm/.toolchains/raylib-wasm ./scripts/wasm_e2e_smoke.sh` passed with `[METRIC] wasm_smoke fps=31 policyReady=1 state_before=0 state_after=1` and `[METRIC] wasm_ai_toggle on=1 off=0`.
- Evidence: `RAYLIB_WASM_ROOT=/Users/wgkim/Downloads/understanding-slam-raylib-wasm/.toolchains/raylib-wasm DURATION_SEC=8 SAMPLE_MS=400 ./scripts/wasm_ai_stability.sh` passed with `[STABILITY] duration_sec=8.1 cpu_throttle=1 max_score=5 gameovers=0 ai_on_samples=20 playing_samples=20`.
- Outcome: `AI TOGGLE`/`FLAP` are now rendered inside raylib HUD and work in both native and WASM paths (WASM via canvas-coordinate bridge).

## Follow-up Verification (Mobile Touch Anywhere Start/Flap)

- Evidence: forced rebuild (`cmake --build build-wasm --target flappy-bird --clean-first -j`) applied updated `web/emshell.html` shell logic to `build-wasm/flappy-bird.html`.
- Evidence: non-button touch probe passed with `[METRIC] touch_anywhere before_state=0 after_state=1 before_flap=0 after_flap=1`.
- Evidence: regression check `RAYLIB_WASM_ROOT=/Users/wgkim/Downloads/understanding-slam-raylib-wasm/.toolchains/raylib-wasm ./scripts/wasm_e2e_smoke.sh` passed.
- Outcome: On iPad/Android-style touch input, tapping any non-AI area of the canvas triggers start/flap while AI button touch remains AI toggle.

## Follow-up Verification (Portable WASM Onboarding + Cache Hygiene)

- [x] Update `.gitignore` to ignore local build/cache directories (`build-cmake/`, `build-wasm/`, `node_modules/`).
- [x] Improve README with concrete setup steps for `raylib wasm not found` (`RAYLIB_WASM_ROOT`) on fresh clones.
- [x] Improve `scripts/check_wasm_prereqs.sh` error output with candidate path + actionable commands.
- [x] Remove existing local cache/build directories from working tree.
- [x] Add one-command bootstrap script (`./scripts/setup_raylib_wasm.sh`) that clones/builds/installs raylib wasm into repo-local toolchain path.

## Error Log (symptom -> root cause -> fix -> evidence)

- Build failed with `unterminated conditional directive` in `src/app/App.cpp` -> stray `#ifdef EMSCRIPTEN` in anonymous namespace -> removed unmatched directive -> native build now succeeds.
- WASM smoke timed out waiting for `window.__flappyDebug` -> runtime aborted with `emscripten_sleep`/async mismatch -> added `-sASYNCIFY=1` for Emscripten link -> runtime progressed and debug state became available.
- Browser ONNX model failed with HTTP 404 on `/trained_models/flappy_bird_rl.onnx` -> ORT-Web URL fetch cannot see MEMFS-preloaded assets -> switched to `Module.FS.readFile` model bytes and exported `FS` runtime method -> smoke reports `policyReady=1`.
- WASM AI underperformed vs native under CPU load -> browser bridge returned stale `runtime.last` while async inference was still pending and fallback path injected random actions -> switched to awaited async bridge (`__flappyInferAsync` + `EM_ASYNC_JS`) and deterministic fallback using prior signal -> throttled stability run now reaches score 19 without gameover (30s, 6x throttle).

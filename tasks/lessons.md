# Lessons

## 2026-02-21

- Correction: Planning/task artifacts for ref1 requests must be written in the ref1 worktree, not only in the primary repository.
- Rule to prevent recurrence: When work targets `ref1`, create/update `tasks/*` under `/Users/wgkim/Downloads/understanding-slam-raylib-wasm-ref1/` first.
- Applied in: ref1 WASM proposal review and evaluation task.
- Correction: AI-on-web scope was initially left as optional branches, then user fixed direction to WASM v2.
- Rule to prevent recurrence: When user selects a migration variant (e.g., WASM v2), lock it in `tasks/todo.md` immediately and remove alternative-scope ambiguity.
- Applied in: ref1 WASM migration planning update after user-selected WASM v2.
- Correction: WASM v2 requirement was interpreted as AI-only focus, but original AI ON/OFF mode preservation is mandatory.
- Rule to prevent recurrence: For mode-migration tasks, explicitly preserve existing user control contracts (e.g., `A` key AI ON/OFF) unless user asks to change them.
- Applied in: ref1 WASM v2 planning update to retain AI/AI-OFF behavior parity.
- Correction: FPS sync was assumed from runtime behavior without first validating source-of-truth frame-rate contracts in original pygame/raylib code.
- Rule to prevent recurrence: For parity requests, first verify explicit target timing/constants in reference code, then enforce that contract in migrated runtime.
- Applied in: wasm timing sync task using pygame/raylib 30 FPS contract checks.
- Correction: Mobile UX parity requirements (left AI toggle button and touch flap behavior) were initially treated as optional shell enhancements.
- Rule to prevent recurrence: Treat mobile input parity as core behavior for WASM delivery and validate with touch-emulated browser checks before closing.
- Applied in: Android/iPad control mapping and audio unlock hardening.
- Correction: HUD control request was interpreted as HTML overlay button placement, but the intended behavior was in-canvas raylib-rendered controls (same model as SLAM mode buttons).
- Rule to prevent recurrence: For control/UI requests in game runtimes, confirm whether controls must be rendered inside the game canvas before implementing DOM overlays.
- Applied in: ref1 in-canvas AI/FLAP button migration for native + WASM parity.
- Correction: Scope clarification emphasized that parity/layout fixes must not modify pygame references.
- Rule to prevent recurrence: For ref1 runtime/UI requests, limit edits to raylib native and wasm paths unless the user explicitly asks to change pygame/training code.
- Applied in: floor-centered in-canvas AI/FLAP layout update and dual-runtime verification.
- Correction: Mobile touch behavior expected global screen touch for start/flap, not only taps inside the FLAP button bounds.
- Rule to prevent recurrence: For mobile input requests, treat full-canvas touch as default gameplay input unless the user explicitly asks for button-only touch.
- Applied in: iPad/Android touch-anywhere start/flap behavior update in wasm shell bridge.
- Correction: AI debug frame-stack preview stayed at old vertical slot after removing the High-score line, causing visually awkward spacing.
- Rule to prevent recurrence: When HUD rows are removed/reordered, re-anchor dependent overlays (e.g., AI frame previews) relative to surviving labels such as `Score`.
- Applied in: ref1 branch `ref1/ai-maps-below-score` frame preview repositioning under score.
- Correction: README/prereq guidance did not sufficiently cover fresh-clone environments where `RAYLIB_WASM_ROOT` is unset or path-changed.
- Rule to prevent recurrence: For external/onboarding build docs, include both quick-fix environment exports and a reproducible local toolchain build path.
- Applied in: ref1 WASM prereq docs/script update and cache hygiene pass.
- Correction: Requiring manual toolchain setup in multiple steps increased onboarding friction and repeated environment mistakes.
- Rule to prevent recurrence: Provide a single bootstrap command that installs repo-local toolchains and emits the exact `source` step for environment activation.
- Applied in: `scripts/setup_raylib_wasm.sh` introduction and README bootstrap path.

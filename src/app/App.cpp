/**
 * @file src/app/App.cpp
 * @brief Implementation for App.
 */

#include "app/App.h"

#include <cstdio>

#ifdef EMSCRIPTEN
#include <emscripten/emscripten.h>
#endif

namespace app {
namespace {
constexpr int kFlapDisplayFrames = 15;

/**
 * @brief Converts game state enum to a human-readable label.
 * @param state Game state enum value.
 * @return Static text label for logs.
 */
const char* GameStateToString(game::GameState state) {
  switch (state) {
    case game::GameState::kReady:
      return "Ready";
    case game::GameState::kPlaying:
      return "Playing";
    case game::GameState::kGameOver:
      return "GameOver";
  }
  return "Unknown";
}

#ifdef EMSCRIPTEN
EM_JS(int, ConsumeWebFlapLatch, (), {
  if (typeof window === 'undefined' || !window.__flappyInputBridge) {
    return 0;
  }
  if (!window.__flappyInputBridge.flap) {
    return 0;
  }
  window.__flappyInputBridge.flap = 0;
  return 1;
});

EM_JS(int, ConsumeWebAiToggleLatch, (), {
  if (typeof window === 'undefined' || !window.__flappyInputBridge) {
    return 0;
  }
  if (!window.__flappyInputBridge.aiToggle) {
    return 0;
  }
  window.__flappyInputBridge.aiToggle = 0;
  return 1;
});

/**
 * @brief Writes runtime debug values into window.__flappyDebug for e2e checks.
 */
EM_JS(void,
      PublishFlappyDebugState,
      (int aiControl,
       int policyReady,
       int gameState,
       int score,
       int highScore,
       int manualFlapCount,
       int birdXMilli,
       int birdYMilli,
       int fps,
       int aiButtonX,
       int aiButtonY,
       int aiButtonW,
       int aiButtonH,
       int flapButtonX,
       int flapButtonY,
       int flapButtonW,
       int flapButtonH),
      {
        if (typeof window === 'undefined') return;
        if (!window.__flappyDebug) window.__flappyDebug = {};
        window.__flappyDebug.aiControl = !!aiControl;
        window.__flappyDebug.policyReady = !!policyReady;
        window.__flappyDebug.gameState = gameState;
        window.__flappyDebug.score = score;
        window.__flappyDebug.highScore = highScore;
        window.__flappyDebug.manualFlapCount = manualFlapCount;
        window.__flappyDebug.birdX = birdXMilli / 1000.0;
        window.__flappyDebug.birdY = birdYMilli / 1000.0;
        window.__flappyDebug.fps = fps;
        window.__flappyDebug.aiButtonX = aiButtonX;
        window.__flappyDebug.aiButtonY = aiButtonY;
        window.__flappyDebug.aiButtonW = aiButtonW;
        window.__flappyDebug.aiButtonH = aiButtonH;
        window.__flappyDebug.flapButtonX = flapButtonX;
        window.__flappyDebug.flapButtonY = flapButtonY;
        window.__flappyDebug.flapButtonW = flapButtonW;
        window.__flappyDebug.flapButtonH = flapButtonH;
        const canvas = document.getElementById('canvas');
        if (canvas) {
          const rect = canvas.getBoundingClientRect();
          window.__flappyDebug.canvasWidth = canvas.width;
          window.__flappyDebug.canvasHeight = canvas.height;
          window.__flappyDebug.canvasCssWidth = rect.width;
          window.__flappyDebug.canvasCssHeight = rect.height;
        }
      });
#endif

}  // namespace

/**
 * @brief Builds application runtime and initializes all subsystems.
 * @param config Runtime configuration object.
 */
App::App(const Config& config)
    : config_(config),
      rng_(static_cast<uint32_t>(GetTime() * 1000000.0)),
      context_(config.screen.width, config.screen.height, config.screen.fps, "FlappyBird-RL"),
      policy_(config.ai.modelPath,
              config.ai.inputSize,
              config.ai.frameStack,
              config.ai.inferenceBackend),
      aiAgent_(config_, &policy_, &rng_) {
  SetTraceLogLevel(LOG_INFO);
  LogStartupConfig();
  InitializeAssets();
  InitializeCollisionMasks();
  InitializeGame();
  InitializeAiPipeline();
  InitializeDebugTextures();
}

/**
 * @brief Runs the main loop until the window is closed.
 * @return Process exit code.
 */
int App::Run() {
  TraceLog(LOG_INFO, "[App] Entering Run loop.");
#ifdef EMSCRIPTEN
  emscripten_set_main_loop_arg(App::RunFrameCallback, this, 0, true);
  TraceLog(LOG_INFO, "[App] Main loop handed off to Emscripten.");
  return 0;
#else
  while (!WindowShouldClose()) {
    RunOneFrame();
  }
  TraceLog(LOG_INFO, "[App] Run loop terminated (window closed).");
  return 0;
#endif
}

#ifdef EMSCRIPTEN
/**
 * @brief Samples browser-side touch/click latches once per frame.
 */
void App::PollWebInput() {
  webFlapPressed_ = webFlapPressed_ || (ConsumeWebFlapLatch() != 0);
  webAiTogglePressed_ = webAiTogglePressed_ || (ConsumeWebAiToggleLatch() != 0);
}

/**
 * @brief Static callback trampoline for emscripten main loop.
 * @param userData App instance pointer.
 */
void App::RunFrameCallback(void* userData) {
  if (userData == nullptr) {
    return;
  }
  static_cast<App*>(userData)->RunOneFrame();
}
#endif

/**
 * @brief Executes one frame of input, simulation, and rendering.
 */
void App::RunOneFrame() {
  if (WindowShouldClose()) {
#ifdef EMSCRIPTEN
    emscripten_cancel_main_loop();
#endif
    return;
  }
#ifdef EMSCRIPTEN
  PollWebInput();
#endif
  HandleGlobalInput();
  const float targetStep = 1.0F / static_cast<float>(config_.screen.fps);
#ifdef EMSCRIPTEN
  const double nowMs = emscripten_get_now();
  float frameDelta = targetStep;
  if (webLastFrameTimeMs_ > 0.0) {
    frameDelta = static_cast<float>((nowMs - webLastFrameTimeMs_) / 1000.0);
    if (frameDelta <= 0.0F) {
      frameDelta = targetStep;
    }
  }
  webLastFrameTimeMs_ = nowMs;
#else
  float frameDelta = GetFrameTime();
  if (frameDelta <= 0.0F) {
    frameDelta = targetStep;
  }
#endif
  simulationAccumulator_ += frameDelta;
  if (simulationAccumulator_ < targetStep) {
    return;
  }
  simulationAccumulator_ -= targetStep;
  if (simulationAccumulator_ > targetStep * 4.0F) {
    simulationAccumulator_ = targetStep * 4.0F;
  }

  Update();

  Draw();
#ifdef EMSCRIPTEN
  PublishWebDebugState();
  webFlapPressed_ = false;
#endif
  uiFlapPressed_ = false;
}

/**
 * @brief Returns screen-space rectangle for AI toggle HUD button.
 * @return Rectangle bounds.
 */
Rectangle App::AiToggleButtonRect() const {
  constexpr float kButtonWidth = 132.0F;
  constexpr float kButtonHeight = 30.0F;
  constexpr float kButtonGap = 8.0F;

  const float totalWidth = (kButtonWidth * 2.0F) + kButtonGap;
  const float floorTop = config_.screen.baseY;
  const float floorHeight = static_cast<float>(config_.screen.height) - floorTop;
  const float x = (static_cast<float>(config_.screen.width) - totalWidth) * 0.5F;
  const float y = floorTop + (floorHeight - kButtonHeight) * 0.5F;
  return Rectangle{x, y, kButtonWidth, kButtonHeight};
}

/**
 * @brief Returns screen-space rectangle for flap HUD button.
 * @return Rectangle bounds.
 */
Rectangle App::FlapButtonRect() const {
  constexpr float kButtonGap = 8.0F;
  const Rectangle aiRect = AiToggleButtonRect();
  return Rectangle{aiRect.x + aiRect.width + kButtonGap, aiRect.y, aiRect.width, aiRect.height};
}

/**
 * @brief Consumes one pointer press from mouse or touch.
 * @param position Output pointer press position.
 * @return True when a new press was detected.
 */
bool App::ConsumePointerPress(Vector2* position) {
  if (position == nullptr) {
    return false;
  }

  if (IsMouseButtonPressed(MOUSE_BUTTON_LEFT)) {
    *position = GetMousePosition();
    return true;
  }

  const int touchCount = GetTouchPointCount();
  const bool touchDown = touchCount > 0;
  const bool touchPressed = touchDown && !touchDownLastFrame_;
  touchDownLastFrame_ = touchDown;
  if (!touchPressed) {
    return false;
  }

  *position = GetTouchPosition(0);
  return true;
}

/**
 * @brief Handles global one-shot input keys such as AI toggle and reset.
 */
void App::HandleGlobalInput() {
  // Allow the user to toggle AI control or reset the run without leaving play mode.
  bool aiTogglePressed = IsKeyPressed(KEY_A);
  bool spacePressed = IsKeyPressed(KEY_SPACE);
#ifdef EMSCRIPTEN
  aiTogglePressed = aiTogglePressed || webAiTogglePressed_;
  spacePressed = spacePressed || webFlapPressed_;
#endif

#ifndef EMSCRIPTEN
  Vector2 pressPosition{};
  if (ConsumePointerPress(&pressPosition)) {
    if (CheckCollisionPointRec(pressPosition, AiToggleButtonRect())) {
      aiTogglePressed = true;
    } else if (CheckCollisionPointRec(pressPosition, FlapButtonRect())) {
      uiFlapPressed_ = true;
      spacePressed = true;
    }
  }
#endif

  if (policy_.HasModel() && aiTogglePressed) {
    aiControl_ = !aiControl_;
    aiAgent_.Reset();
    TraceLog(LOG_INFO, "[Input] AI control %s.", aiControl_ ? "enabled" : "disabled");
    if (aiControl_) {
      WarmupAi();
    }
  }

  if (spacePressed) {
    if (game_->State() == game::GameState::kReady) {
      game_->Start();
      TraceLog(LOG_INFO, "[Input] Game start requested (state=%s -> Playing).", GameStateToString(game::GameState::kReady));
    } else if (game_->State() == game::GameState::kGameOver) {
      game_->Reset();
      aiAgent_.Reset();
      showAiFlap_ = false;
      aiFlapCounter_ = 0;
      TraceLog(LOG_INFO,
               "[Input] Game reset after GameOver (high=%d).",
               game_->HighScore());
    }
  }
#ifdef EMSCRIPTEN
  webAiTogglePressed_ = false;
#endif
}

/**
 * @brief Advances one gameplay frame including AI action resolution.
 */
void App::Update() {
  if (game_->State() != game::GameState::kPlaying) {
    return;
  }

  bool flapRequested = false;

  // When AI control is live, render to the off-screen buffer and query the policy.
  if (aiControl_ && policy_.HasModel()) {
    const ai::AiDecision decision = EvaluateAiDecision();

    flapRequested = decision.action == 1;
    TraceLog(LOG_DEBUG,
             "[AI] Decision action=%d probs=[%.3f, %.3f]",
             decision.action,
             decision.probabilities[0],
             decision.probabilities[1]);

    if (flapRequested) {
      showAiFlap_ = true;
      aiFlapCounter_ = kFlapDisplayFrames;
      TraceLog(LOG_INFO,
               "[AI] Flap triggered (prob=%.3f score=%d).",
               decision.probabilities[1],
               game_->Score());
    }
  } else if (IsKeyPressed(KEY_SPACE)
#ifdef EMSCRIPTEN
             || webFlapPressed_
#endif
             || uiFlapPressed_
  ) {
    flapRequested = true;
    ++manualFlapCount_;
    TraceLog(LOG_INFO, "[Input] Player flap request accepted (score=%d).", game_->Score());
  }

  if (flapRequested && jumpSound_.IsValid()) {
    PlaySound(jumpSound_.Get());
  }

  UpdateWorld(flapRequested);
}

/**
 * @brief Draws one complete frame, including HUD and overlays.
 */
void App::Draw() {
  if (aiControl_ && policy_.HasModel()) {
    UpdateDebugTextures();
  }

  gfx::DrawingScope drawing;
  ClearBackground(BLACK);

  DrawGameScene();
  DrawHud();
  DrawAiDebugHud();

  if (game_->State() == game::GameState::kReady) {
    DrawText("Press SPACE to start",
             config_.screen.width / 2 - MeasureText("Press SPACE to start", 20) / 2,
             config_.screen.height / 2,
             20,
             WHITE);
    TraceLog(LOG_DEBUG, "[HUD] Showing Ready prompt.");
  }

  if (game_->State() == game::GameState::kGameOver) {
    DrawText("Press SPACE to restart",
             config_.screen.width / 2 - MeasureText("Press SPACE to restart", 20) / 2,
             config_.screen.height / 2,
             20,
             WHITE);
    TraceLog(LOG_DEBUG, "[HUD] Showing GameOver prompt.");
  }
}

#ifdef EMSCRIPTEN
/**
 * @brief Exposes runtime debug values for browser-side e2e validation.
 */
void App::PublishWebDebugState() const {
  const game::BirdState& bird = game_->Bird();
  const Rectangle aiButton = AiToggleButtonRect();
  const Rectangle flapButton = FlapButtonRect();
  PublishFlappyDebugState(aiControl_ ? 1 : 0,
                          policy_.HasModel() ? 1 : 0,
                          static_cast<int>(game_->State()),
                          game_->Score(),
                          game_->HighScore(),
                          manualFlapCount_,
                          static_cast<int>(bird.position.x * 1000.0F),
                          static_cast<int>(bird.position.y * 1000.0F),
                          GetFPS(),
                          static_cast<int>(aiButton.x),
                          static_cast<int>(aiButton.y),
                          static_cast<int>(aiButton.width),
                          static_cast<int>(aiButton.height),
                          static_cast<int>(flapButton.x),
                          static_cast<int>(flapButton.y),
                          static_cast<int>(flapButton.width),
                          static_cast<int>(flapButton.height));
}
#endif

}  // namespace app

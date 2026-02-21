/**
 * @file src/ai/OnnxPolicy.cpp
 * @brief Implementation for OnnxPolicy.
 */

#include "ai/OnnxPolicy.h"

#include <algorithm>
#include <filesystem>
#include <iostream>
#include <stdexcept>

#ifndef FLAPPY_USE_ONNX_RUNTIME
#define FLAPPY_USE_ONNX_RUNTIME 1
#endif

#ifndef FLAPPY_WASM_JS_POLICY
#define FLAPPY_WASM_JS_POLICY 0
#endif

#if FLAPPY_USE_ONNX_RUNTIME
#include "ai/OnnxPolicyProvider.h"
#endif

#if defined(EMSCRIPTEN) && FLAPPY_WASM_JS_POLICY
#include <emscripten/emscripten.h>
#endif

namespace ai {
namespace {
#if FLAPPY_USE_ONNX_RUNTIME
constexpr const char* kInputName = "input";
constexpr const char* kOutputName = "output";
#endif

/**
 * @brief Converts inference backend enum to display text.
 * @param backend Backend enum.
 * @return Backend label string.
 */
const char* BackendToString(app::InferenceBackend backend) {
  switch (backend) {
    case app::InferenceBackend::kCoreMl:
      return "CoreML";
    case app::InferenceBackend::kCpu:
      return "CPU";
    case app::InferenceBackend::kAuto:
      return "Auto";
  }
  return "Unknown";
}

/**
 * @brief Normalizes and clamps policy probabilities to [0,1] and unit sum.
 * @param raw Input probability pair.
 * @return Normalized probability pair.
 */
std::array<float, 2> NormalizeProbabilities(const std::array<float, 2>& raw) {
  const float clamped0 = std::clamp(raw[0], 0.0F, 1.0F);
  const float clamped1 = std::clamp(raw[1], 0.0F, 1.0F);
  const float sum = clamped0 + clamped1;
  if (sum <= 1e-6F) {
    return {0.5F, 0.5F};
  }
  return {clamped0 / sum, clamped1 / sum};
}

#if defined(EMSCRIPTEN) && FLAPPY_WASM_JS_POLICY
/**
 * @brief Synchronous bridge to browser-side policy callback.
 * @param inputPtr Pointer to flat input tensor data.
 * @param inputLen Number of input floats.
 * @param outputPtr Pointer to two-float output buffer.
 */
EM_ASYNC_JS(void, FlappyWebInferSync, (const float* inputPtr, int inputLen, float* outputPtr), {
  let p0 = 0.5;
  let p1 = 0.5;

  if (typeof window !== 'undefined') {
    const heap = HEAPF32;
    const begin = inputPtr >> 2;
    const end = begin + inputLen;

    if (typeof window.__flappyInferAsync === 'function') {
      try {
        const probs = await window.__flappyInferAsync(Array.from(heap.subarray(begin, end)));
        if (Array.isArray(probs) || ArrayBuffer.isView(probs)) {
          if (probs.length >= 2) {
            const candidate0 = Number(probs[0]);
            const candidate1 = Number(probs[1]);
            if (Number.isFinite(candidate0) && Number.isFinite(candidate1)) {
              p0 = candidate0;
              p1 = candidate1;
            }
          }
        }
      } catch (err) {
        // Keep neutral defaults on callback failure.
      }
    } else if (typeof window.__flappyInfer === 'function') {
      try {
        const probs = window.__flappyInfer(Array.from(heap.subarray(begin, end)));
        if (Array.isArray(probs) || ArrayBuffer.isView(probs)) {
          if (probs.length >= 2) {
            const candidate0 = Number(probs[0]);
            const candidate1 = Number(probs[1]);
            if (Number.isFinite(candidate0) && Number.isFinite(candidate1)) {
              p0 = candidate0;
              p1 = candidate1;
            }
          }
        }
      } catch (err) {
        // Keep neutral defaults on callback failure.
      }
    } else {
      // Deterministic heuristic fallback until browser policy callback is injected.
      let sum = 0.0;
      for (let i = begin; i < end; ++i) {
        sum += heap[i];
      }
      const mean = inputLen > 0 ? (sum / inputLen) : 127.5;
      p1 = Math.min(0.95, Math.max(0.05, 1.0 - (mean / 255.0)));
      p0 = 1.0 - p1;
    }
  }

  const outIndex = outputPtr >> 2;
  HEAPF32[outIndex] = p0;
  HEAPF32[outIndex + 1] = p1;
});
#endif

}  // namespace

/**
 * @brief Constructs policy wrapper and tries to load ONNX model session.
 * @param modelPath Model path.
 * @param inputSize Model input width/height.
 * @param frameStack Number of stacked frames in input tensor.
 * @param preferredBackend Preferred inference backend.
 */
OnnxPolicy::OnnxPolicy(const std::string& modelPath,
                       int inputSize,
                       int frameStack,
                       app::InferenceBackend preferredBackend)
    : modelPath_(modelPath),
      inputSize_(inputSize),
      frameStack_(frameStack),
      preferredBackend_(preferredBackend),
      activeBackend_(app::InferenceBackend::kCpu) {
  inputShape_ = {1, frameStack_, inputSize_, inputSize_};
  inputTensorSize_ = static_cast<size_t>(frameStack_) * static_cast<size_t>(inputSize_) *
                     static_cast<size_t>(inputSize_);
  TryLoad();
}

/**
 * @brief Creates ONNX Runtime environment/session and selects backend.
 */
void OnnxPolicy::TryLoad() {
  hasModel_ = false;
  activeBackend_ = app::InferenceBackend::kCpu;

  if (!std::filesystem::exists(modelPath_)) {
    std::cerr << "Failed to load ONNX model: " << modelPath_ << " does not exist" << std::endl;
    return;
  }

#if FLAPPY_USE_ONNX_RUNTIME
  try {
    env_ = std::make_unique<Ort::Env>(ORT_LOGGING_LEVEL_WARNING, "FlappyBird-RL");
    sessionOptions_.SetIntraOpNumThreads(1);
    sessionOptions_.SetGraphOptimizationLevel(GraphOptimizationLevel::ORT_ENABLE_EXTENDED);

    if (WantsCoreMl()) {
      TryEnableCoreMlProvider();
    }

    session_ = std::make_unique<Ort::Session>(*env_, modelPath_.c_str(), sessionOptions_);
    hasModel_ = true;
    LogBackendSelection();
  } catch (const Ort::Exception& ex) {
    std::cerr << "Failed to load ONNX model: " << ex.what() << std::endl;
    hasModel_ = false;
    session_.reset();
  }
#elif defined(EMSCRIPTEN) && FLAPPY_WASM_JS_POLICY
  hasModel_ = true;
  activeBackend_ = app::InferenceBackend::kAuto;
  std::cout << "WASM JS policy bridge active (model path=" << modelPath_ << ")" << std::endl;
#else
  std::cerr << "ONNX Runtime disabled and no WASM JS policy available." << std::endl;
#endif
}

/**
 * @brief Returns whether caller allows attempting CoreML provider.
 * @return True unless explicit CPU mode was requested.
 */
bool OnnxPolicy::WantsCoreMl() const {
  return preferredBackend_ != app::InferenceBackend::kCpu;
}

/**
 * @brief Attempts to append CoreML execution provider to session options.
 * @return True when CoreML provider was enabled.
 */
bool OnnxPolicy::TryEnableCoreMlProvider() {
#if FLAPPY_USE_ONNX_RUNTIME
  std::string errorMessage;
  const bool enabled = TryAppendCoreMlExecutionProvider(&sessionOptions_, &errorMessage);
  if (enabled) {
    activeBackend_ = app::InferenceBackend::kCoreMl;
    return true;
  }

  const bool strictCoreMlRequest = preferredBackend_ == app::InferenceBackend::kCoreMl;
  if (strictCoreMlRequest) {
    std::cerr << "CoreML backend requested but unavailable, fallback to CPU: "
              << errorMessage << std::endl;
  } else if (!errorMessage.empty()) {
    std::cerr << "CoreML auto-selection skipped, fallback to CPU: "
              << errorMessage << std::endl;
  }
#else
  std::cerr << "CoreML provider unavailable because ONNX Runtime support is disabled." << std::endl;
#endif
  return false;
}

/**
 * @brief Logs requested and active backend selection.
 */
void OnnxPolicy::LogBackendSelection() const {
  std::cout << "ONNX Runtime active backend: " << BackendToString(activeBackend_)
            << " (requested=" << BackendToString(preferredBackend_) << ")" << std::endl;
}

/**
 * @brief Runs policy inference for one stacked NCHW tensor.
 * @param input Input tensor values.
 * @return Two action probabilities [no-op, flap].
 */
std::array<float, 2> OnnxPolicy::Infer(const std::vector<float>& input) const {
  if (!hasModel_) {
    throw std::runtime_error("ONNX model is not loaded");
  }
  if (input.size() != inputTensorSize_) {
    throw std::invalid_argument("input tensor size mismatch");
  }

#if FLAPPY_USE_ONNX_RUNTIME
  if (!session_) {
    throw std::runtime_error("ONNX Runtime session is not available");
  }

  try {
    Ort::MemoryInfo memoryInfo = Ort::MemoryInfo::CreateCpu(OrtArenaAllocator, OrtMemTypeDefault);

    std::vector<float> mutableInput(input.begin(), input.end());
    Ort::Value inputTensor = Ort::Value::CreateTensor<float>(memoryInfo,
                                                              mutableInput.data(),
                                                              mutableInput.size(),
                                                              inputShape_.data(),
                                                              inputShape_.size());

    const char* inputNames[] = {kInputName};
    const char* outputNames[] = {kOutputName};

    std::vector<Ort::Value> outputs = session_->Run(Ort::RunOptions{nullptr},
                                                     inputNames,
                                                     &inputTensor,
                                                     1,
                                                     outputNames,
                                                     1);
    float* outputData = outputs.front().GetTensorMutableData<float>();
    return NormalizeProbabilities({outputData[0], outputData[1]});
  } catch (const Ort::Exception& ex) {
    throw std::runtime_error(std::string("ONNX inference failed for model ") + modelPath_ + ": " +
                             ex.what());
  }
#elif defined(EMSCRIPTEN) && FLAPPY_WASM_JS_POLICY
  std::array<float, 2> output{0.5F, 0.5F};
  FlappyWebInferSync(input.data(), static_cast<int>(input.size()), output.data());
  return NormalizeProbabilities(output);
#else
  throw std::runtime_error("Inference backend is not available for this build");
#endif
}

/**
 * @brief Returns currently active backend label.
 * @return Backend label.
 */
const char* OnnxPolicy::ActiveBackendName() const {
#if !FLAPPY_USE_ONNX_RUNTIME && defined(EMSCRIPTEN) && FLAPPY_WASM_JS_POLICY
  return "WebJS";
#else
  return BackendToString(activeBackend_);
#endif
}

/**
 * @brief Returns whether CoreML provider is actively used.
 * @return True when active backend is CoreML.
 */
bool OnnxPolicy::IsUsingCoreMl() const {
  return activeBackend_ == app::InferenceBackend::kCoreMl;
}

}  // namespace ai

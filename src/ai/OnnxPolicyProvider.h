/**
 * @file src/ai/OnnxPolicyProvider.h
 * @brief Declarations for OnnxPolicyProvider.
 */

#pragma once

#include <string>

#ifndef FLAPPY_USE_ONNX_RUNTIME
#define FLAPPY_USE_ONNX_RUNTIME 1
#endif

#if FLAPPY_USE_ONNX_RUNTIME
#include <onnxruntime_cxx_api.h>
#endif

namespace ai {

#if FLAPPY_USE_ONNX_RUNTIME
/**
 * @brief Appends CoreML execution provider to ONNX Runtime session options.
 * @param sessionOptions Session options to modify.
 * @param errorMessage Optional output string for failure reason.
 * @return True if CoreML provider was successfully enabled.
 */
bool TryAppendCoreMlExecutionProvider(Ort::SessionOptions* sessionOptions,
                                      std::string* errorMessage);
#else
/**
 * @brief Stub used when ONNX Runtime support is disabled at compile time.
 * @param sessionOptions Unused placeholder.
 * @param errorMessage Optional output string for failure reason.
 * @return Always false.
 */
bool TryAppendCoreMlExecutionProvider(void* sessionOptions, std::string* errorMessage);
#endif

}  // namespace ai

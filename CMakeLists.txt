cmake_minimum_required(VERSION 3.20)

project(flappybird_cpp_raylib_wasm LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

option(FLAPPY_BUILD_TESTS "Build flappy unit tests" ON)
option(FLAPPY_ENABLE_ONNX "Enable ONNX Runtime backend" ON)
option(FLAPPY_WASM_JS_POLICY "Enable JS policy bridge in WASM builds" ON)

# Main runtime sources.
set(FLAPPY_APP_SOURCES
  src/main.cpp
  src/app/App.cpp
  src/app/App.Init.cpp
  src/app/App.Ai.cpp
  src/app/App.Render.cpp
  src/app/App.Physics.cpp
  src/game/Pipe.cpp
  src/game/Collision.cpp
  src/game/Game.cpp
  src/ai/FrameStack.cpp
  src/ai/OnnxPolicy.cpp
  src/ai/OnnxPolicyProvider.cpp
  src/ai/Preprocess.cpp
  src/ai/AiAgent.cpp
)

# Lightweight unit test sources.
set(FLAPPY_TEST_SOURCES
  tests/test_main.cpp
  src/game/Pipe.cpp
  src/game/Collision.cpp
  src/game/Game.cpp
  src/ai/FrameStack.cpp
  src/ai/OnnxPolicy.cpp
  src/ai/OnnxPolicyProvider.cpp
  src/ai/Preprocess.cpp
  src/ai/AiAgent.cpp
)

add_executable(flappy-bird ${FLAPPY_APP_SOURCES})
target_include_directories(flappy-bird PRIVATE src)
target_compile_options(flappy-bird PRIVATE -Wall -Wextra -Wpedantic)

# raylib discovery: package first, then explicit path fallback.
find_package(raylib QUIET)
if(TARGET raylib)
  set(FLAPPY_RAYLIB_TARGET raylib)
elseif(TARGET raylib::raylib)
  set(FLAPPY_RAYLIB_TARGET raylib::raylib)
else()
  find_path(RAYLIB_INCLUDE_DIR raylib.h)
  find_library(RAYLIB_LIBRARY raylib)
  if(NOT RAYLIB_INCLUDE_DIR OR NOT RAYLIB_LIBRARY)
    message(FATAL_ERROR "raylib not found. Set RAYLIB_INCLUDE_DIR and RAYLIB_LIBRARY.")
  endif()
  add_library(raylib UNKNOWN IMPORTED)
  set_target_properties(raylib PROPERTIES
    IMPORTED_LOCATION "${RAYLIB_LIBRARY}"
    INTERFACE_INCLUDE_DIRECTORIES "${RAYLIB_INCLUDE_DIR}"
  )
  set(FLAPPY_RAYLIB_TARGET raylib)
endif()

target_link_libraries(flappy-bird PRIVATE ${FLAPPY_RAYLIB_TARGET})

# ONNX runtime discovery.
set(FLAPPY_USE_ONNX_RUNTIME_VALUE 0)
if(FLAPPY_ENABLE_ONNX)
  find_path(ONNXRUNTIME_INCLUDE_DIR onnxruntime_cxx_api.h
    PATH_SUFFIXES onnxruntime include/onnxruntime)
  find_library(ONNXRUNTIME_LIBRARY onnxruntime)

  if(ONNXRUNTIME_INCLUDE_DIR AND ONNXRUNTIME_LIBRARY)
    set(FLAPPY_USE_ONNX_RUNTIME_VALUE 1)
    target_include_directories(flappy-bird PRIVATE ${ONNXRUNTIME_INCLUDE_DIR})
    target_link_libraries(flappy-bird PRIVATE ${ONNXRUNTIME_LIBRARY})
  elseif(NOT EMSCRIPTEN)
    message(FATAL_ERROR
      "FLAPPY_ENABLE_ONNX=ON but ONNX Runtime not found. "
      "Set ONNXRUNTIME_INCLUDE_DIR and ONNXRUNTIME_LIBRARY or disable FLAPPY_ENABLE_ONNX.")
  else()
    message(WARNING "ONNX Runtime not found for WASM build; using non-ORT policy backend.")
  endif()
endif()

set(FLAPPY_WASM_JS_POLICY_VALUE 0)
if(EMSCRIPTEN AND FLAPPY_WASM_JS_POLICY)
  set(FLAPPY_WASM_JS_POLICY_VALUE 1)
endif()

target_compile_definitions(flappy-bird PRIVATE
  FLAPPY_USE_ONNX_RUNTIME=${FLAPPY_USE_ONNX_RUNTIME_VALUE}
  FLAPPY_WASM_JS_POLICY=${FLAPPY_WASM_JS_POLICY_VALUE}
)

if(EMSCRIPTEN)
  set_target_properties(flappy-bird PROPERTIES SUFFIX ".html")

  if(NOT FLAPPY_USE_ONNX_RUNTIME_VALUE AND NOT FLAPPY_WASM_JS_POLICY_VALUE)
    message(FATAL_ERROR
      "WASM build requires either FLAPPY_ENABLE_ONNX with wasm-capable ORT or FLAPPY_WASM_JS_POLICY=ON.")
  endif()

  target_link_options(flappy-bird PRIVATE
    "SHELL:-sUSE_GLFW=3"
    "SHELL:-sALLOW_MEMORY_GROWTH=1"
    "SHELL:-sASYNCIFY=1"
    "SHELL:-sASSERTIONS=1"
    "SHELL:-sWASM=1"
    "SHELL:-sFORCE_FILESYSTEM=1"
    "SHELL:-sEXPORTED_RUNTIME_METHODS=['HEAPF32','FS']"
    "SHELL:--shell-file ${CMAKE_SOURCE_DIR}/web/emshell.html"
    "SHELL:--preload-file ${CMAKE_SOURCE_DIR}/assets@/assets"
    "SHELL:--preload-file ${CMAKE_SOURCE_DIR}/trained_models@/trained_models"
  )
endif()

if(FLAPPY_BUILD_TESTS)
  enable_testing()
  add_executable(flappy-tests ${FLAPPY_TEST_SOURCES})
  target_include_directories(flappy-tests PRIVATE src)
  target_compile_options(flappy-tests PRIVATE -Wall -Wextra -Wpedantic)
  target_compile_definitions(flappy-tests PRIVATE
    FLAPPY_USE_ONNX_RUNTIME=${FLAPPY_USE_ONNX_RUNTIME_VALUE}
    FLAPPY_WASM_JS_POLICY=${FLAPPY_WASM_JS_POLICY_VALUE}
  )
  target_link_libraries(flappy-tests PRIVATE ${FLAPPY_RAYLIB_TARGET})
  if(FLAPPY_USE_ONNX_RUNTIME_VALUE)
    target_include_directories(flappy-tests PRIVATE ${ONNXRUNTIME_INCLUDE_DIR})
    target_link_libraries(flappy-tests PRIVATE ${ONNXRUNTIME_LIBRARY})
  endif()
  add_test(NAME flappy-tests COMMAND flappy-tests)
endif()

#!/bin/bash
# Spike 0.5: llama.cpp with the Vulkan backend for the Pixel (arm64), plus llama-bench, built the
# way the app builds it (shared libs, backends loaded at runtime, CPU variants), into
# ~/ws/llama.cpp/build-android-vk. Headers first: git clone KhronosGroup/Vulkan-Headers and
# KhronosGroup/SPIRV-Headers into $VK, then for each `cmake -S X -B X/build -DCMAKE_INSTALL_PREFIX=$VK/prefix && cmake --install X/build`.
set -euo pipefail
source ~/.zprofile >/dev/null 2>&1
VK=$HOME/.hermes/cache/scratch/vk
LLAMA=$HOME/ws/llama.cpp
NDK=$ANDROID_NDK_HOME
SYSROOT=$(ls -d $NDK/toolchains/llvm/prebuilt/*/sysroot)
BUILD=$LLAMA/build-android-vk
cmake -S $LLAMA -B $BUILD \
  -DCMAKE_TOOLCHAIN_FILE=$NDK/build/cmake/android.toolchain.cmake \
  -DANDROID_ABI=arm64-v8a -DANDROID_PLATFORM=android-28 -DANDROID_STL=c++_shared \
  -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=ON \
  -DLLAMA_BUILD_COMMON=ON -DLLAMA_BUILD_TOOLS=ON -DLLAMA_BUILD_EXAMPLES=OFF \
  -DLLAMA_BUILD_TESTS=OFF -DLLAMA_BUILD_SERVER=OFF \
  -DLLAMA_OPENSSL=OFF -DLLAMA_CURL=OFF \
  -DGGML_NATIVE=OFF -DGGML_BACKEND_DL=ON -DGGML_CPU_ALL_VARIANTS=ON \
  -DGGML_LLAMAFILE=OFF -DGGML_OPENMP=OFF \
  -DGGML_VULKAN=ON \
  -DVulkan_INCLUDE_DIR=$VK/prefix/include \
  -DVulkan_LIBRARY=$SYSROOT/usr/lib/aarch64-linux-android/28/libvulkan.so \
  -DVulkan_GLSLC_EXECUTABLE=$NDK/shader-tools/darwin-x86_64/glslc \
  -DSPIRV-Headers_DIR=$VK/prefix/share/cmake/SPIRV-Headers
cmake --build $BUILD -j --target llama-bench llama-completion
ls -la $BUILD/bin

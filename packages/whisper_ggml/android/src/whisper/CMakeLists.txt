# The Flutter tooling requires that developers have CMake 3.10 or later
# installed. You should not increase this version, as doing so will cause
# the plugin to fail to compile for some customers of the plugin.
cmake_minimum_required(VERSION 3.10)

project(whisper_flutter_library LANGUAGES C CXX)

set(CMAKE_C_STANDARD 11)
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)

set(W ${CMAKE_CURRENT_SOURCE_DIR}/whisper.cpp)

# Vendored whisper.cpp v1.9.5, CPU backend only. The arch/ sources are
# internally guarded per architecture, so compiling arm + x86 on every ABI
# is safe; the wrong-arch files compile to nothing.
file(GLOB GGML_SRC
    ${W}/ggml/src/*.c
    ${W}/ggml/src/*.cpp
    ${W}/ggml/src/ggml-cpu/*.c
    ${W}/ggml/src/ggml-cpu/*.cpp
    ${W}/ggml/src/ggml-cpu/arch/arm/*.c
    ${W}/ggml/src/ggml-cpu/arch/arm/*.cpp
    ${W}/ggml/src/ggml-cpu/arch/x86/*.c
    ${W}/ggml/src/ggml-cpu/arch/x86/*.cpp
    ${W}/ggml/src/ggml-cpu/amx/*.cpp
    ${W}/ggml/src/ggml-cpu/tiled/*.cpp
)

# One engine library per CPU level. gurbani_voice_search builds up to three
# (see packages/whisper_ggml/PATCHES.md) and the Dart side loads the best one
# the phone supports (/proc/cpuinfo), so old phones keep working:
#   libwhisper.so        baseline armv8-a (every phone, upstream default)
#   libwhisper_dp.so     + dot product + fp16 (armv8.2, ~2018+ phones)
#   libwhisper_i8mm.so   + int8 matrix multiply (armv8.6, ~2022+ phones)
# A single -march build is not an option: armv8.2-a flags SIGILLed on armv8.0
# devices (upstream issue #15).
function(whisper_engine SUFFIX MARCH)
    set(CORE whisper_core${SUFFIX})
    add_library(${CORE} STATIC ${GGML_SRC}
        ${W}/src/whisper.cpp
        # stubbed out except on Apple arm64; whisper.cpp always references it
        ${W}/src/aneforge/whisper-aneforge.cpp)
    target_include_directories(${CORE} PUBLIC
        ${W}/include
        ${W}/ggml/include
        ${W}/ggml/src
        ${W}/ggml/src/ggml-cpu
        ${W}/src
    )
    target_compile_definitions(${CORE} PUBLIC GGML_USE_CPU)
    # Bionic gates cpu_set_t / CPU_ZERO / sched_setaffinity (used by ggml's
    # Android thread-affinity code since v1.9.3) behind _GNU_SOURCE.
    target_compile_definitions(${CORE} PRIVATE _GNU_SOURCE)
    # Upstream generates these from git; we vendor a fixed release.
    target_compile_definitions(${CORE} PRIVATE WHISPER_VERSION="1.9.5")
    target_compile_options(${CORE} PRIVATE -O3 -ffunction-sections -fdata-sections ${MARCH})

    set(LIB whisper_flutter${SUFFIX})
    add_library(${LIB} SHARED main.cpp)
    set_target_properties(${LIB} PROPERTIES OUTPUT_NAME "whisper${SUFFIX}")
    target_compile_definitions(${LIB} PUBLIC DART_SHARED_LIB)
    target_compile_options(${LIB} PRIVATE -O3 -ffunction-sections -fdata-sections ${MARCH})
    target_link_options(${LIB} PRIVATE -Wl,--gc-sections)
    target_link_libraries(${LIB} PRIVATE ${CORE} ${CMAKE_THREAD_LIBS_INIT})
endfunction()

whisper_engine("" "")
if(ANDROID_ABI STREQUAL "arm64-v8a")
    whisper_engine("_dp" "-march=armv8.2-a+dotprod+fp16")
    whisper_engine("_i8mm" "-march=armv8.6-a+dotprod+fp16+i8mm")
endif()

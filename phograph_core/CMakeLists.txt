cmake_minimum_required(VERSION 3.16)
project(phograph_core CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

if(MSVC AND NOT DEFINED CMAKE_MSVC_RUNTIME_LIBRARY)
    set(CMAKE_MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>")
endif()

# Core library
add_library(phograph_core STATIC
    src/pho_value.cc
    src/pho_prim.cc
    src/pho_prim_arith.cc
    src/pho_prim_compare.cc
    src/pho_prim_logic.cc
    src/pho_prim_string.cc
    src/pho_prim_list.cc
    src/pho_prim_dict.cc
    src/pho_prim_type.cc
    src/pho_prim_data.cc
    src/pho_prim_error.cc
    src/pho_eval.cc
    src/pho_serial.cc
    src/pho_bridge.cc
    src/pho_draw.cc
    src/pho_prim_canvas.cc
    src/pho_prim_scene.cc
    src/pho_prim_draw.cc
    src/pho_prim_input.cc
    src/pho_prim_anim.cc
    src/pho_prim_io.cc
    src/pho_thread.cc
    src/pho_debug.cc
    src/pho_prim_future.cc
    src/pho_prim_channel.cc
    src/pho_prim_effect.cc
    src/pho_codegen.cc
    src/pho_prim_math.cc
    src/pho_prim_fileio.cc
    src/pho_prim_socket.cc
    src/pho_prim_sound.cc
    src/pho_prim_midi.cc
    src/pho_prim_locale.cc
    src/pho_prim_crypto.cc
    src/pho_prim_image.cc
    src/pho_prim_bitmap.cc
    src/pho_prim_net.cc
    src/pho_prim_date.cc
    src/pho_prim_methodref.cc
)

target_include_directories(phograph_core PUBLIC src)

# The host supplies its native services. Standalone tests use local stubs.
if(PHOGRAPH_PLATFORM_SOURCES)
    target_sources(phograph_core PRIVATE ${PHOGRAPH_PLATFORM_SOURCES})
else()
    target_sources(phograph_core PRIVATE
        src/pho_platform_stub.cc src/plugins/SoundPlugin.cpp src/plugins/MIDIPlugin.cpp)
endif()

if(WIN32)
    target_compile_definitions(phograph_core PUBLIC
        UNICODE _UNICODE _WIN32_WINNT=0x0A00 _CRT_SECURE_NO_WARNINGS _USE_MATH_DEFINES NOMINMAX)
    target_link_libraries(phograph_core PRIVATE ws2_32 bcrypt gdi32 user32)
endif()
if(MSVC)
    target_compile_options(phograph_core PUBLIC "$<$<COMPILE_LANGUAGE:CXX>:/utf-8>")
endif()

if(APPLE)
    find_library(COREAUDIO_LIB CoreAudio)
    find_library(AUDIOTOOLBOX_LIB AudioToolbox)
    find_library(COREMIDI_LIB CoreMIDI)
    find_library(COREGRAPHICS_LIB CoreGraphics)
    find_library(CORETEXT_LIB CoreText)
    find_library(IMAGEIO_LIB ImageIO)
    find_library(CORESERVICES_LIB CoreServices)
    find_library(SECURITY_LIB Security)
    find_library(FOUNDATION_LIB Foundation)
    target_link_libraries(phograph_core
        ${COREAUDIO_LIB}
        ${AUDIOTOOLBOX_LIB}
        ${COREMIDI_LIB}
        ${COREGRAPHICS_LIB}
        ${CORETEXT_LIB}
        ${IMAGEIO_LIB}
        ${CORESERVICES_LIB}
        ${SECURITY_LIB}
        ${FOUNDATION_LIB}
    )
endif()

include(CTest)
if(NOT BUILD_TESTING)
    return()
endif()

# These tests use assert(), including in Release builds.
if(MSVC)
    add_compile_options(/UNDEBUG)
else()
    add_compile_options(-UNDEBUG)
endif()

set(PHOGRAPH_ROOT "${CMAKE_CURRENT_SOURCE_DIR}/..")
function(phograph_test name)
    add_executable(${name} tests/${name}.cc)
    target_link_libraries(${name} PRIVATE phograph_core)
    add_test(NAME ${name} COMMAND ${name} ${ARGN})
endfunction()

phograph_test(test_hp25 "${PHOGRAPH_ROOT}/examples/hp25.json")
foreach(name IN ITEMS test_eval test_phase2 test_phase3 test_bridge test_scene
        test_phase6 test_phase7 test_phase8 test_phase9 test_phase10
        test_comprehensive test_phase11_28)
    phograph_test(${name})
endforeach()

if(APPLE)
    phograph_test(test_e2e_compile)
    set_tests_properties(test_e2e_compile PROPERTIES WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}")
endif()

if(APPLE OR WIN32)
    find_package(Python3 REQUIRED COMPONENTS Interpreter)
    add_executable(test_harness "${PHOGRAPH_ROOT}/test_harness.cc")
    target_link_libraries(test_harness PRIVATE phograph_core)
    add_test(NAME test_examples COMMAND "${Python3_EXECUTABLE}"
        "${PHOGRAPH_ROOT}/test_examples.py" --harness $<TARGET_FILE:test_harness> --engine-only)
    add_test(NAME test_libraries COMMAND "${Python3_EXECUTABLE}"
        "${PHOGRAPH_ROOT}/tests/test_libraries.py" --harness $<TARGET_FILE:test_harness>)
    if(APPLE)
        add_test(NAME test_editor_models COMMAND "${Python3_EXECUTABLE}"
            "${PHOGRAPH_ROOT}/test_examples.py" --harness $<TARGET_FILE:test_harness> --editor-only)
    endif()
endif()

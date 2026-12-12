cmake_minimum_required(VERSION 3.22.1)
project(hte_sonic_engine LANGUAGES CXX)

add_library(hte_sonic SHARED sonic_engine.cpp)
target_compile_features(hte_sonic PRIVATE cxx_std_17)
target_compile_options(hte_sonic PRIVATE -Wall -Wextra -Werror -fno-exceptions -fno-rtti)

if(ANDROID)
    target_sources(hte_sonic PRIVATE sonic_jni.cpp)
    target_link_libraries(hte_sonic PRIVATE android log)
endif()

option(HTE_SONIC_BUILD_TESTS "Build host-side HTE Sonic DSP tests" OFF)
if(HTE_SONIC_BUILD_TESTS AND NOT ANDROID)
    enable_testing()
    add_executable(hte_sonic_native_tests
        tests/sonic_engine_test.cpp
        sonic_engine.cpp
    )
    target_include_directories(hte_sonic_native_tests PRIVATE ${CMAKE_CURRENT_SOURCE_DIR})
    target_compile_features(hte_sonic_native_tests PRIVATE cxx_std_17)
    target_compile_options(hte_sonic_native_tests PRIVATE -Wall -Wextra -Werror)
    add_test(NAME hte_sonic_native_tests COMMAND hte_sonic_native_tests)
endif()

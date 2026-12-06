cmake_minimum_required(VERSION 3.22.1)
project(hte_sonic_engine LANGUAGES CXX)

add_library(hte_sonic SHARED
    sonic_engine.cpp
    sonic_jni.cpp
)

target_compile_features(hte_sonic PRIVATE cxx_std_17)
target_compile_options(hte_sonic PRIVATE
    -Wall -Wextra -Werror
    -fno-exceptions
    -fno-rtti
    -ffast-math
)
target_link_libraries(hte_sonic PRIVATE android log)

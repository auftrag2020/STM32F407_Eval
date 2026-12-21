cmake_minimum_required(VERSION 3.20)

project(stm32f407_blinky LANGUAGES C ASM)

set(CMAKE_C_STANDARD 11)
set(CMAKE_EXPORT_COMPILE_COMMANDS ON)

set(MCU_FLAGS -mcpu=cortex-m4 -mthumb -mfpu=fpv4-sp-d16 -mfloat-abi=hard)
set(LINKER_SCRIPT ${CMAKE_SOURCE_DIR}/linker/STM32F407VE.ld)

# Every .c/.h under src/ is part of the build. The list is re-scanned at each
# configure; scripts/build.ps1 configures before every build, so adding or
# moving files needs no edit here. (No CONFIGURE_DEPENDS: with Ninja it adds a
# glob-check step that is counted in the [n/N] progress but never shown.)
file(GLOB_RECURSE APP_SOURCES
    ${CMAKE_SOURCE_DIR}/src/*.c
    ${CMAKE_SOURCE_DIR}/src/*.h
)

# Every folder that holds a header is an include path, and only those: headers
# are always included by bare name (#include "Led.h"), never with a folder.
set(APP_INCLUDE_DIRS "")
foreach(src IN LISTS APP_SOURCES)
    if(src MATCHES "\\.h$")
        get_filename_component(dir ${src} DIRECTORY)
        list(APPEND APP_INCLUDE_DIRS ${dir})
    endif()
endforeach()
list(REMOVE_DUPLICATES APP_INCLUDE_DIRS)

# Enforce that rule (and unique header names); fails the configure, and so the
# build, with file:line of each offending #include. Third-party code is exempt.
include(${CMAKE_SOURCE_DIR}/cmake/include_rules.cmake)
check_include_rules(
    FILES   ${APP_SOURCES}
    EXCLUDE ${CMAKE_SOURCE_DIR}/src/Os/FreeRTOS-Kernel
)

# The FreeRTOS kernel (src/Os/FreeRTOS-Kernel, V11.3.3) is picked up by the glob
# above like any other module: its core .c files, the GCC ARM_CM4F port, and the
# include/ and port folders as include paths. Only the CM4F port and no
# portable/MemMang/heap_x.c are kept in the tree (static allocation only), so
# don't copy other ports or heaps into src/ or they will be compiled too.

add_executable(${PROJECT_NAME} ${APP_SOURCES})
set_target_properties(${PROJECT_NAME} PROPERTIES SUFFIX ".elf")

# Per-file build report: one OK / WARNING / ERROR line per .c, then the link result.
set(BUILD_REPORT -DBR_ROOT=${CMAKE_SOURCE_DIR} -P ${CMAKE_SOURCE_DIR}/cmake/build_report.cmake --)
set_target_properties(${PROJECT_NAME} PROPERTIES
    C_COMPILER_LAUNCHER "${CMAKE_COMMAND};-DBR_MODE=compile;${BUILD_REPORT}"
    C_LINKER_LAUNCHER   "${CMAKE_COMMAND};-DBR_MODE=link;${BUILD_REPORT}"
)
target_include_directories(${PROJECT_NAME} PRIVATE ${APP_INCLUDE_DIRS})

target_compile_options(${PROJECT_NAME} PRIVATE
    ${MCU_FLAGS}
    -Wall -Wextra
    -ffunction-sections -fdata-sections
    $<$<CONFIG:Debug>:-Og -g3>
    $<$<CONFIG:Release>:-O2 -g>
)

target_link_options(${PROJECT_NAME} PRIVATE
    ${MCU_FLAGS}
    -T${LINKER_SCRIPT}
    -nostartfiles
    --specs=nano.specs --specs=nosys.specs
    -Wl,--gc-sections
    -Wl,-Map=${PROJECT_NAME}.map,--cref
    -Wl,--print-memory-usage
)
set_property(TARGET ${PROJECT_NAME} APPEND PROPERTY LINK_DEPENDS ${LINKER_SCRIPT})

add_custom_command(TARGET ${PROJECT_NAME} POST_BUILD
    COMMAND ${CMAKE_OBJCOPY} -O ihex   $<TARGET_FILE:${PROJECT_NAME}> ${PROJECT_NAME}.hex
    COMMAND ${CMAKE_OBJCOPY} -O binary $<TARGET_FILE:${PROJECT_NAME}> ${PROJECT_NAME}.bin
    COMMAND ${CMAKE_SIZE} $<TARGET_FILE:${PROJECT_NAME}>
    VERBATIM
)

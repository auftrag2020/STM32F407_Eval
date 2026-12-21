# Compiler/linker launcher that prints one status line per build step.
#
# Used as C_COMPILER_LAUNCHER / C_LINKER_LAUNCHER:
#   cmake -DBR_MODE=compile|link -DBR_ROOT=<source dir> -P build_report.cmake -- <tool> <args...>
#
# Runs <tool>, then prints one tag line
#   [OK] src/Led/Led.c        [WARNING] src/main.c        [ERROR] src/Timer/Timer.c
# (or the .elf name for the link step), followed by the tool's own output, and
# exits with the tool's exit code. scripts/build.ps1 merges the tag into Ninja's
# "[n/N] Building ..." line and colours the diagnostics.

cmake_minimum_required(VERSION 3.29) # cmake_language(EXIT)

# Collect the wrapped command: everything after "--".
set(cmd "")
set(found FALSE)
math(EXPR last "${CMAKE_ARGC} - 1")
foreach(i RANGE ${last})
    if(found)
        list(APPEND cmd "${CMAKE_ARGV${i}}")
    elseif(CMAKE_ARGV${i} STREQUAL "--")
        set(found TRUE)
    endif()
endforeach()
if(NOT cmd)
    message(FATAL_ERROR "build_report.cmake: no command after --")
endif()

# Name of the thing being built: the source after -c, or the output after -o.
if(BR_MODE STREQUAL "link")
    set(flag "-o")
else()
    set(flag "-c")
endif()
set(name "?")
list(FIND cmd "${flag}" idx)
if(idx GREATER_EQUAL 0)
    math(EXPR idx "${idx} + 1")
    list(GET cmd ${idx} name)
    if(BR_MODE STREQUAL "link")
        get_filename_component(name "${name}" NAME)
    elseif(IS_ABSOLUTE "${name}" AND BR_ROOT)
        file(RELATIVE_PATH name "${BR_ROOT}" "${name}")
    endif()
endif()

execute_process(
    COMMAND ${cmd}
    RESULT_VARIABLE rc
    OUTPUT_VARIABLE out
    ERROR_VARIABLE err
)
set(log "${out}${err}")
string(STRIP "${log}" log)

string(REGEX MATCHALL "(^|\n)[^\n]*(warning|Warning):" w "${log}")
list(LENGTH w n_warn)

if(NOT rc EQUAL 0)
    set(line "[ERROR] ${name}")
elseif(n_warn GREATER 0)
    set(line "[WARNING] ${name}")
else()
    set(line "[OK] ${name}")
endif()

if(log)
    message(NOTICE "${line}\n${log}")
else()
    message(NOTICE "${line}")
endif()

if(NOT rc EQUAL 0)
    if(NOT rc MATCHES "^[0-9]+$")
        set(rc 1) # e.g. "No such file or directory"
    endif()
    cmake_language(EXIT ${rc})
endif()

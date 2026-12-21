# Include rules, checked at every configure (scripts/build.ps1 configures before
# every build, so a violation fails the build).
#
#   1. A project header is included by its bare name: #include "Led.h",
#      never #include "Led/Led.h" or "../Led.h". Every folder that holds a
#      header is already an include path, so the folder layout can change
#      without touching any #include.
#   2. Header names are unique across src/, so a bare name always means one file.
#
# Usage: check_include_rules(<files> EXCLUDE <dirs>)
#   <files>  all .c/.h files of the build
#   <dirs>   third-party trees exempt from rule 1 (their own includes are kept as
#            shipped); they still count for rule 2.

function(check_include_rules)
    cmake_parse_arguments(ARG "" "" "FILES;EXCLUDE" ${ARGN})
    set(errors "")

    # Rule 1: no path in a quoted #include.
    foreach(f IN LISTS ARG_FILES)
        set(skip FALSE)
        foreach(ex IN LISTS ARG_EXCLUDE)
            string(FIND "${f}" "${ex}/" pos)
            if(pos EQUAL 0)
                set(skip TRUE)
            endif()
        endforeach()
        if(skip)
            continue()
        endif()

        file(READ "${f}" content)
        string(REGEX MATCHALL "(^|\n)[ \t]*#[ \t]*include[ \t]*\"[^\"\n]*[/\\\\][^\"\n]*\"" hits "${content}")
        foreach(hit IN LISTS hits)
            string(REGEX REPLACE "^\n" "" hit "${hit}")
            string(FIND "${content}" "${hit}" at)
            string(SUBSTRING "${content}" 0 ${at} before)
            string(REGEX MATCHALL "\n" nl "${before}")
            list(LENGTH nl line)
            math(EXPR line "${line} + 1")
            string(REGEX REPLACE ".*\"([^\"]*)\".*" "\\1" inc "${hit}")
            get_filename_component(bare "${inc}" NAME)
            file(RELATIVE_PATH rel "${CMAKE_SOURCE_DIR}" "${f}")
            string(APPEND errors "  ${rel}:${line}: #include \"${inc}\" -> use #include \"${bare}\"\n")
        endforeach()
    endforeach()

    # Rule 2: unique header names.
    set(seen_names "")
    foreach(f IN LISTS ARG_FILES)
        if(NOT f MATCHES "\\.h$")
            continue()
        endif()
        get_filename_component(name "${f}" NAME)
        string(TOLOWER "${name}" key) # Windows file names are case-insensitive
        file(RELATIVE_PATH rel "${CMAKE_SOURCE_DIR}" "${f}")
        if(DEFINED _hdr_${key})
            string(APPEND errors "  ${rel}: header name \"${name}\" also used by ${_hdr_${key}}\n")
        else()
            set(_hdr_${key} "${rel}")
        endif()
    endforeach()

    if(errors)
        message(FATAL_ERROR "Include rules violated (see cmake/include_rules.cmake):\n${errors}")
    endif()
endfunction()

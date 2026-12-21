# CMake toolchain file for the Arm GNU Toolchain (arm-none-eabi-gcc).
# The compiler must be on PATH, or set ARM_GCC_ROOT to the install folder.

set(CMAKE_SYSTEM_NAME Generic)
set(CMAKE_SYSTEM_PROCESSOR arm)

if(DEFINED ENV{ARM_GCC_ROOT})
    set(_bin "$ENV{ARM_GCC_ROOT}/bin/")
else()
    set(_bin "")
endif()

if(CMAKE_HOST_WIN32)
    set(_exe ".exe")
else()
    set(_exe "")
endif()

set(CMAKE_C_COMPILER   "${_bin}arm-none-eabi-gcc${_exe}")
set(CMAKE_ASM_COMPILER "${_bin}arm-none-eabi-gcc${_exe}")
set(CMAKE_OBJCOPY      "${_bin}arm-none-eabi-objcopy${_exe}" CACHE FILEPATH "")
set(CMAKE_SIZE         "${_bin}arm-none-eabi-size${_exe}"    CACHE FILEPATH "")

# Bare metal: don't try to link a test executable during compiler checks.
set(CMAKE_TRY_COMPILE_TARGET_TYPE STATIC_LIBRARY)

set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)

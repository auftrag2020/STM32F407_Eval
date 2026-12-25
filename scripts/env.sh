# Put the tools of toolchain/ first on PATH. Source it, don't run it:
#   source scripts/env.sh
# The other .sh scripts do this themselves; you only need it to call
# arm-none-eabi-gdb, cmake, JLinkExe, ... by hand.
_tc="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/toolchain"
if [[ -x "$_tc/gcc/bin/arm-none-eabi-gcc" ]]; then
    export ARM_GCC_ROOT="$_tc/gcc"
fi
PATH="$_tc/gcc/bin:$_tc/cmake/bin:$_tc/ninja:$_tc/jlink:$_tc/openocd/bin:$PATH"
export PATH
unset _tc

#!/usr/bin/env bash
# Install the Linux build tools into toolchain/ (not committed to git), in the
# same versions as on Windows. Safe to run again: it skips what is already there.
# Usage: ./scripts/setup_linux.sh
#
# GCC, CMake, Ninja and OpenOCD are downloaded and checked against pinned SHA-256
# sums. OpenOCD flashes the board and reads RTT through the J-Trace.
# Optional: the SEGGER J-Link software (RTT Viewer window, same tool as on
# Windows). SEGGER wants a person to accept its terms, so download the 64-bit TGZ
# in a browser into ~/Downloads (or toolchain/downloads) and run this script again:
#   https://www.segger.com/downloads/jlink/JLink_Linux_V818_x86_64.tgz
# The scripts use it instead of OpenOCD once it is there.
# sudo is needed once, for the rule that gives normal users access to the probe.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tc="$root/toolchain"
dl="$tc/downloads"
[[ "$(uname -s)-$(uname -m)" == Linux-x86_64 ]] || { echo "This script supports 64-bit x86 Linux only." >&2; exit 1; }
for t in curl unzip xz sha256sum; do
    command -v "$t" >/dev/null || { echo "$t is missing: sudo apt install curl unzip xz-utils" >&2; exit 1; }
done
mkdir -p "$dl"

# fetch <url> <file name> <sha256>
fetch() {
    local f="$dl/$2"
    if ! echo "$3  $f" | sha256sum --check --status 2>/dev/null; then
        echo "Downloading $2"
        curl -fL --progress-bar -o "$f.part" "$1"
        echo "$3  $f.part" | sha256sum --check --status || { echo "Checksum mismatch: $2" >&2; exit 1; }
        mv "$f.part" "$f"
    fi
}
# unpack <archive> <target folder>: extract aside, then rename, so that an
# interrupted run never leaves a half-filled tool folder behind.
unpack() {
    local tmp="$2.tmp"
    rm -rf "$tmp"; mkdir -p "$tmp"
    echo "Unpacking $(basename "$1")"
    case "$1" in
        *.zip) unzip -q "$1" -d "$tmp" ;;
        *)     tar -xf "$1" -C "$tmp" --strip-components=1 ;;
    esac
    rm -rf "$2"; mv "$tmp" "$2"
}

if [[ ! -x "$tc/gcc/bin/arm-none-eabi-gcc" ]]; then
    a=arm-gnu-toolchain-14.2.rel1-x86_64-arm-none-eabi.tar.xz
    fetch "https://developer.arm.com/-/media/Files/downloads/gnu/14.2.rel1/binrel/$a" "$a" \
        62a63b981fe391a9cbad7ef51b17e49aeaa3e7b0d029b36ca1e9c3b2a9b78823
    unpack "$dl/$a" "$tc/gcc"
fi
if [[ ! -x "$tc/cmake/bin/cmake" ]]; then
    a=cmake-4.3.0-linux-x86_64.tar.gz
    fetch "https://github.com/Kitware/CMake/releases/download/v4.3.0/$a" "$a" \
        201bdabe17a54e017f119cffa247648e9c44327e52473c2cc60a88fded94652a
    unpack "$dl/$a" "$tc/cmake"
fi
if [[ ! -x "$tc/ninja/ninja" ]]; then
    a=ninja-1.12.1-linux.zip
    fetch "https://github.com/ninja-build/ninja/releases/download/v1.12.1/ninja-linux.zip" "$a" \
        6f98805688d19672bd699fbbfa2c2cf0fc054ac3df1f0e6a47664d963d530255
    unpack "$dl/$a" "$tc/ninja"
fi

if [[ ! -x "$tc/openocd/bin/openocd" ]]; then
    a=xpack-openocd-0.12.0-7-linux-x64.tar.gz
    fetch "https://github.com/xpack-dev-tools/openocd-xpack/releases/download/v0.12.0-7/$a" "$a" \
        94b3790983beaf8ed57e646c0620dd66d705fddae03d290823a6ed3b439468d6
    unpack "$dl/$a" "$tc/openocd"
fi

if [[ ! -x "$tc/jlink/JLinkExe" ]]; then
    tgz="$(ls -t "$dl"/JLink_Linux_*_x86_64.tgz "$HOME"/Downloads/JLink_Linux_*_x86_64.tgz 2>/dev/null | head -1 || true)"
    if [[ -n "$tgz" ]]; then unpack "$tgz" "$tc/jlink"; fi
fi
rules=/etc/udev/rules.d/60-segger-probe.rules
if [[ ! -f $rules ]]; then
    echo "Installing the USB access rule for SEGGER probes (sudo)"
    echo 'SUBSYSTEM=="usb", ATTR{idVendor}=="1366", MODE="0660", GROUP="plugdev", TAG+="uaccess"' |
        sudo tee "$rules" >/dev/null
    sudo udevadm control --reload-rules
    sudo udevadm trigger --subsystem-match=usb
fi

echo
"$tc/gcc/bin/arm-none-eabi-gcc" --version | head -1
"$tc/cmake/bin/cmake" --version | head -1
echo "ninja $("$tc/ninja/ninja" --version)"
"$tc/openocd/bin/openocd" --version 2>&1 | head -1
if [[ -x "$tc/jlink/JLinkExe" ]]; then echo "SEGGER J-Link: $tc/jlink (used for flashing)"
else echo "SEGGER J-Link: not installed (optional, OpenOCD is used)"; fi

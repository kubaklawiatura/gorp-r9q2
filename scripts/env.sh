#!/usr/bin/env bash
# Portable build environment for GORP Recovery (SM-G990B2 / r9q2)
# Usage: source scripts/env.sh (optionally override GORP_ROOT=/path/to/workspace)

_REAL_DIR="${GORP_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
ln -sfn "$_REAL_DIR" /tmp/gorp-r9q2

export GORP_ROOT="/tmp/gorp-r9q2"
export TC_ROOT="${GORP_ROOT}/.toolchains"
# Mirror host-sysroot (~18 MB) into a real space-free /tmp path so Kbuild's fixdep never sees "AOSP S21fe" via realpath
if [ ! -d /tmp/gorp-sysroot/usr ]; then
    cp -a "${TC_ROOT}/host-sysroot" /tmp/gorp-sysroot
fi
export SYSROOT="/tmp/gorp-sysroot"

# Recommended Kbuild flags (run kernel build from space-free staging or bwrap --bind)
export KBUILD_COMMON_ARGS="ARCH=arm64 HOSTCC=gcc CC=clang LLVM=1 LLVM_IAS=1 CLANG_TRIPLE=aarch64-linux-gnu- CROSS_COMPILE=aarch64-linux-android-"

# Portable Rust (no ~/.rustup or ~/.cargo touched)
export RUSTUP_HOME="${TC_ROOT}/rustup"
export CARGO_HOME="${TC_ROOT}/cargo"

# Android NDK r27c (for cross-compiling Rust gorp binary)
export ANDROID_NDK_HOME="${TC_ROOT}/android-ndk-r27c"
export NDK_LLVM_BIN="${ANDROID_NDK_HOME}/toolchains/llvm/prebuilt/linux-x86_64/bin"
export CC_aarch64_linux_android="${NDK_LLVM_BIN}/aarch64-linux-android30-clang"
export AR_aarch64_linux_android="${NDK_LLVM_BIN}/llvm-ar"
export CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER="${NDK_LLVM_BIN}/aarch64-linux-android30-clang"

# Kernel 5.4 Clang 14 + GNU binutils 4.9
export KERNEL_CLANG_BIN="${TC_ROOT}/clang-r450784e/bin"
export KERNEL_GCC_BIN="${TC_ROOT}/aarch64-linux-android-4.9/bin"

# Host sysroot for Kbuild (libssl-dev, libelf-dev, zlib1g-dev, libzstd-dev, bison, flex, m4, gawk, cpio, lz4, dtc)
export BISON_PKGDATADIR="${SYSROOT}/usr/share/bison"
export M4="${SYSROOT}/usr/bin/m4"
export PKG_CONFIG_SYSROOT_DIR="${SYSROOT}"
export PKG_CONFIG_LIBDIR="${SYSROOT}/usr/lib/x86_64-linux-gnu/pkgconfig:${SYSROOT}/usr/share/pkgconfig"
export C_INCLUDE_PATH="${SYSROOT}/usr/include:${SYSROOT}/usr/include/x86_64-linux-gnu"
export LIBRARY_PATH="${SYSROOT}/usr/lib/x86_64-linux-gnu"
export HOSTCFLAGS="-I${SYSROOT}/usr/include -I${SYSROOT}/usr/include/x86_64-linux-gnu"
export HOSTLDFLAGS="-L${SYSROOT}/usr/lib/x86_64-linux-gnu"

# Portable tools on PATH (venv Python with fonttools, Cargo, host-sysroot tools, uv, AOSP scripts)
export PATH="${TC_ROOT}/venv/bin:${CARGO_HOME}/bin:${SYSROOT}/usr/bin:${TC_ROOT}/bin:${TC_ROOT}/tools:${PATH}"

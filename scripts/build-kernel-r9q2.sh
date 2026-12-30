#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/env.sh"

KSRC_REPO="${GORP_ROOT}/src/kernel"
OUT_FINAL="${GORP_ROOT}/out/kernel"
mkdir -p "${OUT_FINAL}"

# 1. Generate clean r9q2_gorp_defconfig from r9q_eur_openx2_defconfig
BASE_CFG="${KSRC_REPO}/arch/arm64/configs/vendor/r9q_eur_openx2_defconfig"
GORP_CFG="${KSRC_REPO}/arch/arm64/configs/vendor/r9q2_gorp_defconfig"

grep -v -E '^(CONFIG_|# CONFIG_)(CRYPTO_FIPS|SECURITY_DEFEX|FIVE|PROCA|UH|RKP|KSU|CNSS2|CNSS_UTILS|CNSS_QMI_SVC|CNSS_GENL|WCNSS_MEM_PRE_ALLOC|QCA_CLD_WLAN|BCM_DHD_WLAN|LOCALVERSION|LOCALVERSION_AUTO|INPUT_SEC_INPUT|SEC_DEBUG_TSP_LOG|INPUT_TOUCHSCREEN_TCLMV2|INPUT_SEC_SECURE_TOUCH|TOUCHSCREEN_DUMP_MODE|INPUT_SEC_NOTIFIER|TOUCHSCREEN_SLSI|TOUCHSCREEN_SYNAPTICS)(=| is not set)' "${BASE_CFG}" > "${GORP_CFG}"
cat >> "${GORP_CFG}" <<'EOF'
CONFIG_LOCALVERSION="-gorp-r9q2"
# CONFIG_LOCALVERSION_AUTO is not set
# CONFIG_CRYPTO_FIPS is not set
# CONFIG_SECURITY_DEFEX is not set
# CONFIG_FIVE is not set
# CONFIG_PROCA is not set
# CONFIG_UH is not set
# CONFIG_RKP is not set
# CONFIG_KSU is not set
# CONFIG_CNSS2 is not set
# CONFIG_CNSS_UTILS is not set
# CONFIG_CNSS_QMI_SVC is not set
# CONFIG_CNSS_GENL is not set
# CONFIG_WCNSS_MEM_PRE_ALLOC is not set
# CONFIG_QCA_CLD_WLAN is not set
# CONFIG_BCM_DHD_WLAN is not set
# Build Samsung touchscreen stack built-in (=y) because Fox/GORP ramdisk does not insmod touch .ko
CONFIG_INPUT_SEC_INPUT=y
CONFIG_SEC_DEBUG_TSP_LOG=y
CONFIG_INPUT_TOUCHSCREEN_TCLMV2=y
CONFIG_INPUT_SEC_SECURE_TOUCH=y
CONFIG_TOUCHSCREEN_DUMP_MODE=y
CONFIG_INPUT_SEC_NOTIFIER=y
CONFIG_TOUCHSCREEN_SLSI=y
CONFIG_TOUCHSCREEN_SYNAPTICS=y
CONFIG_STAR_K250A_LEGO=m
CONFIG_SECURITY_SELINUX=y
CONFIG_SECURITY_SELINUX_DEVELOP=y
EOF

# 2. Stage space-free /tmp directories so Kbuild & fixdep never see "AOSP S21fe"
KSRC="/tmp/gorp-ksrc"
KOUT="/tmp/gorp-kout"
CRES="/tmp/gorp-clang-res"
CBIN="/tmp/gorp-clang-bin"
KGCC="/tmp/gorp-gcc"

rm -rf "${KSRC}" "${KOUT}" "${CRES}" "${CBIN}" "${KGCC}"
mkdir -p "${KSRC}" "${KOUT}" "${CRES}" "${CBIN}" "${KGCC}"
cp -a "${KSRC_REPO}/." "${KSRC}/"
rm -rf "${KSRC}/.git"
cp -a "${TC_ROOT}/clang-r450784e/lib64/clang/14.0.7/include" "${CRES}/include"
cp -a "${TC_ROOT}/aarch64-linux-android-4.9/." "${KGCC}/"

cat > "${CBIN}/clang" <<EOF
#!/usr/bin/env bash
exec "${KERNEL_CLANG_BIN}/clang" -resource-dir="${CRES}" "\$@"
EOF
chmod +x "${CBIN}/clang"

export PATH="${CBIN}:${KERNEL_CLANG_BIN}:${KGCC}/bin:${SYSROOT}/usr/bin:${PATH}"

cd "${KOUT}"
JOBS="$(nproc --all)"

MAKE_ARGS=(
    -j"${JOBS}"
    -C "${KSRC}"
    O="${KOUT}"
    ARCH=arm64
    HOSTCC=gcc
    CC="${CBIN}/clang"
    LD=ld.lld
    AR=llvm-ar
    NM=llvm-nm
    OBJCOPY=llvm-objcopy
    OBJDUMP=llvm-objdump
    READELF=llvm-readelf
    STRIP=llvm-strip
    LLVM=1
    LLVM_IAS=1
    CLANG_TRIPLE=aarch64-linux-gnu-
    CROSS_COMPILE="${KGCC}/bin/aarch64-linux-android-"
)

echo "=== [1/4] Configuring r9q2_gorp_defconfig ==="
make "${MAKE_ARGS[@]}" vendor/r9q2_gorp_defconfig

echo "=== Verifying critical .config flags ==="
grep -E "CONFIG_MACH_R9Q_EUR_OPENX2|CONFIG_INPUT_SEC_INPUT|CONFIG_TOUCHSCREEN_SLSI|CONFIG_TOUCHSCREEN_SYNAPTICS|CONFIG_STAR_K250A_LEGO|CONFIG_SDP=|CONFIG_FSCRYPT_SDP=|CONFIG_CRYPTO_FIPS|CONFIG_SECURITY_DEFEX|CONFIG_FIVE|CONFIG_SECURITY_SELINUX" "${KOUT}/.config"
grep -q "^CONFIG_MACH_R9Q_EUR_OPENX2=y$" "${KOUT}/.config"
grep -q "^CONFIG_INPUT_SEC_INPUT=y$" "${KOUT}/.config"
grep -q "^CONFIG_TOUCHSCREEN_SLSI=y$" "${KOUT}/.config"
grep -q "^CONFIG_TOUCHSCREEN_SYNAPTICS=y$" "${KOUT}/.config"
grep -q "^CONFIG_STAR_K250A_LEGO=m$" "${KOUT}/.config"
grep -q "^# CONFIG_CRYPTO_FIPS is not set$" "${KOUT}/.config"

echo "=== [2/4] Compiling Image + dtbs + snvm.ko ==="
make "${MAKE_ARGS[@]}" Image dtbs
rm -rf "${KOUT}/.thinlto-cache"
make "${MAKE_ARGS[@]}" M=drivers/nfc/snvm modules

echo "=== [3/4] Collecting artifacts ==="
cp "${KOUT}/.config" "${OUT_FINAL}/kernel.config"
cp "${KOUT}/arch/arm64/boot/Image" "${OUT_FINAL}/Image"
find "${KOUT}/arch/arm64/boot/dts" -name "r9q_eur_openx2_*.dtbo" -exec cp {} "${OUT_FINAL}/" \;
find "${KOUT}/arch/arm64/boot/dts" -name "lahaina*.dtb" -exec cp {} "${OUT_FINAL}/" \;

SNVM_KO="$(find "${KOUT}" -name "snvm.ko" | head -n 1)"
if [ -z "${SNVM_KO}" ]; then
    echo "ERROR: snvm.ko not built!" >&2
    exit 1
fi
cp "${SNVM_KO}" "${OUT_FINAL}/snvm.ko.unstripped"
"${KERNEL_CLANG_BIN}/llvm-strip" --strip-debug -o "${OUT_FINAL}/snvm.ko" "${SNVM_KO}"

# Build r9q2 recovery_dtbo.img if dtbos were produced
if ls "${OUT_FINAL}"/r9q_eur_openx2_*.dtbo >/dev/null 2>&1; then
    python3 "${TC_ROOT}/tools/mkdtboimg.py" create "${OUT_FINAL}/r9q2_dtbo.img" --page_size=4096 "${OUT_FINAL}"/r9q_eur_openx2_*.dtbo
fi

echo "=== [4/4] Verifying vermagic & cleaning /tmp staging ==="
strings "${OUT_FINAL}/Image" | grep -m 1 "Linux version 5.4" || true
strings "${OUT_FINAL}/snvm.ko" | grep "^vermagic=" || true
ls -lh "${OUT_FINAL}"

rm -rf "${KSRC}" "${KOUT}" "${CRES}" "${CBIN}" "${KGCC}"
echo "KERNEL_BUILD_SUCCESS"

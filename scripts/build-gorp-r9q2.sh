#!/usr/bin/env bash
# Package GORP Recovery for Samsung Galaxy S21 FE 5G SM-G990B2 (r9q2)
# Usage: bash /tmp/gorp-r9q2/build-gorp-r9q2.sh [--stage1|--stage2] [--dtbo fox|r9q2]
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/env.sh"

STAGE="stage1"
DTBO_MODE="fox"
for arg in "$@"; do
    case "$arg" in
        --stage1) STAGE="stage1" ;;
        --stage2) STAGE="stage2" ;;
        --dtbo=fox) DTBO_MODE="fox" ;;
        --dtbo=r9q2) DTBO_MODE="r9q2" ;;
        *) echo "Unknown arg: $arg" >&2; exit 1 ;;
    esac
done

GORP_REPO="${GORP_ROOT}/src/gorp-recovery"
KOUT="${GORP_ROOT}/out/kernel"
WORK="${GORP_ROOT}/out/pack_${STAGE}"
DIST="${GORP_ROOT}/out/release"
PART_SIZE=100663296
AVB_KEY="${GORP_ROOT}/avb-keys/gorp-4096.pem"

rm -rf "${WORK}"
mkdir -p "${WORK}/fox" "${WORK}/mods" "${DIST}"

# 1. Verify required compiled artifacts exist
for req in "${KOUT}/Image" "${KOUT}/snvm.ko" "${GORP_REPO}/target/release/gorp-pack" "${GORP_REPO}/target/aarch64-linux-android/release/gorp" "${GORP_ROOT}/src/r9q-fox-recovery.img" "${AVB_KEY}"; do
    [ -f "$req" ] || { echo "Missing required file: $req" >&2; exit 1; }
done

# 2. Build hybrid recovery base image (Fox ramdisk + our EUR_OPENX2 kernel Image)
python3 "${TC_ROOT}/tools/unpack_bootimg.py" \
    --boot_img "${GORP_ROOT}/src/r9q-fox-recovery.img" \
    --out "${WORK}/fox" \
    --format mkbootimg > "${WORK}/fox_args.txt"

DTBO_PATH="${WORK}/fox/recovery_dtbo"
if [ "${DTBO_MODE}" = "r9q2" ]; then
    DTBO_PATH="${KOUT}/r9q2_dtbo.img"
fi

# Rebuild boot image v2 keeping Fox header, cmdline, ramdisk, dtb, and selected recovery_dtbo
python3 - "${WORK}/fox_args.txt" "${KOUT}/Image" "${DTBO_PATH}" "${WORK}/hybrid.img" "${TC_ROOT}/tools/mkbootimg.py" <<'PY'
import shlex, subprocess, sys

args_file, kernel_img, dtbo_img, out_img, mkbootimg = sys.argv[1:6]
tokens = shlex.split(open(args_file).read())
out_tokens = []
i = 0
while i < len(tokens):
    tok = tokens[i]
    if tok == "--kernel":
        out_tokens.extend(["--kernel", kernel_img])
        i += 2
    elif tok == "--recovery_dtbo":
        out_tokens.extend(["--recovery_dtbo", dtbo_img])
        i += 2
    else:
        out_tokens.append(tok)
        i += 1
cmd = [sys.executable, mkbootimg] + out_tokens + ["-o", out_img]
subprocess.run(cmd, check=True)
PY

# 3. Prepare stripped snvm.ko and clean modules.dep (no Broadcom dhd.ko)
printf 'snvm.ko:\n' > "${WORK}/mods/modules.dep"

# Always pass --no-mtp to avoid dual USB .rc scripts; in stage2 we replace
# init.recovery.usb.rc cleanly with our unified single-owner MTP+ADB script.
MTP_FLAGS=(--no-mtp)
EXTRA_FILES=()
if [ "${STAGE}" = "stage2" ]; then
    EXTRA_FILES+=(--add-file "${GORP_ROOT}/init.recovery.usb.r9q2.rc=init.recovery.usb.rc")
fi

WALLPAPERS=()
for w in "${GORP_REPO}/resources/wallpapers/"*.JPG; do
    WALLPAPERS+=(--add-file "${w}=gorp/wallpapers/$(basename "${w}")")
done

# 4. Run gorp-pack
"${GORP_REPO}/target/release/gorp-pack" recovery \
    --stock "${WORK}/hybrid.img" \
    --binary "${GORP_REPO}/target/aarch64-linux-android/release/gorp" \
    --config "${GORP_REPO}/devices/r9q2.toml" \
    --font "${GORP_REPO}/resources/fonts/InterVF.ttf" \
    --font-cjk "${GORP_REPO}/resources/fonts/NotoSansSCVF.ttf" \
    --font-license "${GORP_REPO}/resources/fonts/Inter-OFL.txt" \
    --font-cjk-license "${GORP_REPO}/resources/fonts/NotoSansSC-OFL.txt" \
    --mono "${GORP_REPO}/resources/fonts/KirkMono-Regular.ttf" \
    --mono-license "${GORP_REPO}/resources/fonts/KirkMono-OFL.txt" \
    --third-party \
    "${MTP_FLAGS[@]}" \
    --partition-size "${PART_SIZE}" \
    --add-file "${KOUT}/snvm.ko=lib/modules/snvm.ko" \
    --add-file "${WORK}/mods/modules.dep=lib/modules/modules.dep" \
    --add-file "${GORP_REPO}/resources/devices/r9q2.png=gorp/device.png" \
    "${EXTRA_FILES[@]}" \
    "${WALLPAPERS[@]}" \
    --out "${WORK}/packed_unsigned.img"

# 5. Strip unsigned AVBf footer and sign with RSA-4096 via avbtool.py
python3 - "${WORK}/packed_unsigned.img" "${WORK}/raw.img" <<'PY'
import struct, sys
d = open(sys.argv[1], 'rb').read()
if d[-64:-60] != b'AVBf':
    sys.exit('ERROR: missing AVBf footer on packed image')
n = struct.unpack('>Q', d[-52:-44])[0]
open(sys.argv[2], 'wb').write(d[:n])
print(f'raw content: {n} bytes (limit 100663296 bytes, free {100663296 - n} bytes)')
PY

SALT="$(python3 -c 'print("6a" * 32)')"
python3 "${TC_ROOT}/tools/avbtool.py" add_hash_footer \
    --image "${WORK}/raw.img" \
    --partition_size "${PART_SIZE}" \
    --partition_name recovery \
    --algorithm SHA256_RSA4096 \
    --key "${AVB_KEY}" \
    --salt "${SALT}" \
    --internal_release_string gorp-pack

VER="$(sed -n 's/^version = "\(.*\)"$/\1/p' "${GORP_REPO}/Cargo.toml" | head -n 1)"
SUFFIX=""
[ "${STAGE}" = "stage1" ] && SUFFIX="-stage1"
[ "${DTBO_MODE}" = "r9q2" ] && SUFFIX="${SUFFIX}-r9q2dtbo"
OUT_BASE="${DIST}/GORP_${VER}-r9q2${SUFFIX}"

mv "${WORK}/raw.img" "${OUT_BASE}.img"

# 6. Package Odin-compatible POSIX ustar .tar.md5
cp "${OUT_BASE}.img" "${WORK}/recovery.img"
TAR_NAME="$(basename "${OUT_BASE}.tar")"
tar -H ustar -cf "${DIST}/${TAR_NAME}" -C "${WORK}" recovery.img
(cd "${DIST}" && md5sum -t "${TAR_NAME}" >> "${TAR_NAME}" && mv "${TAR_NAME}" "${TAR_NAME}.md5")

# 7. Automated binary audit
echo "=== Binary Audit ==="
stat -c "%s %n" "${OUT_BASE}.img" "${OUT_BASE}.tar.md5"
file "${OUT_BASE}.tar.md5"
python3 "${TC_ROOT}/tools/avbtool.py" info_image --image "${OUT_BASE}.img"

echo "=== Verifying ramdisk prop.default deduplication & assets ==="
"${GORP_REPO}/target/release/gorp-pack" cat "${OUT_BASE}.img" prop.default > "${WORK}/prop.default.out"
grep -E '^(ro\.product\.|ro\.build\.product=)' "${WORK}/prop.default.out" | sort
DUPES="$(grep -E '^(ro\.product\.(device|name|model|system\.device|system_ext\.device|vendor\.device|odm\.device|product\.device|system\.model|system_ext\.model|vendor\.model|odm\.model|product\.model)|ro\.build\.product)=' "${WORK}/prop.default.out" | cut -d= -f1 | sort | uniq -d)"
if [ -n "${DUPES}" ]; then
    echo "ERROR: Duplicate properties found in prop.default:" >&2
    echo "${DUPES}" >&2
    exit 1
fi
echo "Zero duplicate device/model properties verified!"

"${GORP_REPO}/target/release/gorp-pack" list "${OUT_BASE}.img" | grep -E 'gorp/device\.png|lib/modules/|gorp/device\.toml|gorp-mtp\.rc'
echo "STAGE_PACKAGE_SUCCESS: ${OUT_BASE}.img"

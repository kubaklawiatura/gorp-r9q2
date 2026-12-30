<h1 align="center">GORP 1.0.4 — Galaxy S21 FE 5G (<code>SM-G990B2</code> / <code>r9q2</code>)</h1>

<p align="center">
  <a href="LICENSE"><img alt="License" src="https://img.shields.io/badge/license-GPL--3.0--or--later-blue?style=for-the-badge"></a>
  <img alt="Kernel" src="https://img.shields.io/badge/kernel-5.4.274-green?style=for-the-badge">
  <img alt="Device" src="https://img.shields.io/badge/device-SM--G990B2%20(r9q2)-orange?style=for-the-badge">
  <a href="https://github.com/kubaklawiatura/gorp-r9q2/releases"><img alt="Release" src="https://img.shields.io/badge/release-v1.0.4--r9q2-purple?style=for-the-badge"></a>
</p>

<p align="center">
  Unofficial port of <b><a href="https://github.com/yanzihan/gorp-recovery">GORP (Galaxy OneUI Recovery Project)</a></b> to the<br>
  <b>Samsung Galaxy S21 FE 5G Snapdragon 888 rev. 2 (<code>SM-G990B2</code> / <code>r9q2</code>, <code>EUR_OPENX2</code>)</b>.
</p>

---

## Overview

The official GORP release targets the Chinese Galaxy S21 FE (`SM-G9900` / `r9q`). This repository contains the complete patches, device profile, USB gadget script, and portable build scripts needed to reproduce the released **`GORP_1.0.4-r9q2.img`** and **`GORP_1.0.4-r9q2.tar.md5`** images under **GPL-3.0-or-later** (recovery) and **GPL-2.0** (kernel).

## What's Changed for `SM-G990B2` (`r9q2`)

- **Dedicated `r9q2` kernel (`5.4.274-gorp-r9q2`):**
  - Based on `r9q_eur_openx2_defconfig` with built-in touchscreen drivers (`INPUT_SEC_INPUT`, `TOUCHSCREEN_SLSI`, `TOUCHSCREEN_SYNAPTICS`).
  - Disabled Samsung/Knox blockers (`CRYPTO_FIPS`, `SECURITY_DEFEX`, `FIVE`, `PROCA`, `UH`, `RKP`).
  - Skipped `free_initmem()` on `r9q`/`r9q2` to prevent early boot panic.
  - Enforced SELinux **Permissive** mode for recovery runtime tooling.
  - Built `snvm.ko` (`CONFIG_STAR_K250A_LEGO=m`) loaded directly from the recovery ramdisk.
- **Live ZIP Device ID switcher (`r9q` ↔ `r9q2`):**
  - Persistent toggle in *Settings* that dynamically updates `ro.product.*device` in `/dev/__properties__` using `AtomicU32`, `write_volatile`, `kLongFlag` protection, and `FUTEX_WAKE`.
  - Defaults to `r9q` so existing `r9q`/`r9q2` ROM packages flash without assertion errors.
- **Unified USB (`ADB + MTP`):**
  - Single-owner `configs/init.recovery.usb.r9q2.rc` replacing the base ramdisk USB script to prevent gadget conflicts and allow simultaneous ADB + MTP.

## Upstream Base Commits

| Component | Repository | Base Commit | License |
| --- | --- | --- | --- |
| Recovery & packager | [yanzihan/gorp-recovery](https://github.com/yanzihan/gorp-recovery) | `c869a195e0a8f31883cc2f8def34881c99de0e49` | GPL-3.0-or-later |
| Kernel (5.4.274) | [cristeavictor/android_kernel_samsung_sm8350](https://github.com/cristeavictor/android_kernel_samsung_sm8350) | `712600e7926dd27579a2635069fda37956a76cdd` | GPL-2.0 |

## Repository Structure

```text
.
├── configs/
│   └── init.recovery.usb.r9q2.rc   # Unified ADB + MTP USB gadget init script
├── devices/
│   └── r9q2.toml                   # GORP device configuration for SM-G990B2
├── patches/
│   ├── gorp-recovery-r9q2.patch    # Diff against yanzihan/gorp-recovery (c869a19)
│   └── kernel-sm8350-r9q2.patch    # Diff against cristeavictor/android_kernel_samsung_sm8350 (712600e)
├── scripts/
│   ├── env.sh                      # Portable toolchain environment variables
│   ├── build-kernel-r9q2.sh        # Kernel Image + DTBs + snvm.ko builder
│   └── build-gorp-r9q2.sh          # GORP binary, ramdisk & AVB/Odin packer
├── CHANGELOG.md
├── LICENSE                         # GPL-3.0-or-later
└── README.md
```

## Flashing

### Method 1 — Odin (Windows) / `odin4` (Linux)
1. Ensure your bootloader is unlocked and AVB (`vbmeta`) is disabled.
2. Boot into **Download Mode** (power off, hold **Vol+ + Vol-** while connecting USB).
3. Flash `GORP_1.0.4-r9q2.tar.md5` in the **AP** slot (with *Auto-Reboot* disabled).
4. Exit Download Mode with **Vol- + Power**, then immediately switch to **Vol+** (USB connected) to boot straight into GORP.

### Method 2 — Existing Custom Recovery
1. Flash `GORP_1.0.4-r9q2.img` to the **Recovery** partition.
2. Reboot directly to Recovery.

## Reproducing from Source

```bash
# 1. Clone upstream repositories at the pinned commits
git clone https://github.com/yanzihan/gorp-recovery src/gorp-recovery
git -C src/gorp-recovery checkout c869a195e0a8f31883cc2f8def34881c99de0e49

git clone https://github.com/cristeavictor/android_kernel_samsung_sm8350 src/kernel
git -C src/kernel checkout 712600e7926dd27579a2635069fda37956a76cdd

# 2. Apply patches & device config
git -C src/gorp-recovery apply ../../patches/gorp-recovery-r9q2.patch
cp devices/r9q2.toml src/gorp-recovery/devices/r9q2.toml
cp src/gorp-recovery/resources/devices/r9q.png src/gorp-recovery/resources/devices/r9q2.png
git -C src/kernel apply ../../patches/kernel-sm8350-r9q2.patch
cp configs/init.recovery.usb.r9q2.rc init.recovery.usb.r9q2.rc

# 3. Build kernel & pack GORP recovery (with portable toolchains in .toolchains/)
./scripts/build-kernel-r9q2.sh
./scripts/build-gorp-r9q2.sh
```

## Release Checksums (`v1.0.4-r9q2`)

| File | Size | SHA-256 |
| --- | :---: | --- |
| `GORP_1.0.4-r9q2.img` | 96 MB | `1e959516409c2c84ad60e5e011684162c801f4d42a6a3c81df36d1a8f6ab258a` |
| `GORP_1.0.4-r9q2.tar.md5` | 97 MB | `6ee136aeb5033d19bcbc725b1e7677c98a1b1f7ab8f775332e038c9152757d9d` |

## Credits

- **[yanzihan](https://github.com/yanzihan)** — creator of [GORP](https://github.com/yanzihan/gorp-recovery) and the `r9q` base ramdisk image
- **[Kirk Lin](https://github.com/kirklin)** — creator of [Skyward](https://github.com/kirklin/skyward)
- **[cristeavictor](https://github.com/cristeavictor)** & **[samsung-sm8350](https://github.com/samsung-sm8350)** — SM8350 kernel sources
- **[RaikaShinohara](https://github.com/RaikaShinohara)** — `r9q2` kernel notes (`free_initmem()`, `CRYPTO_FIPS`)
- **Samsung** — published GPL kernel source releases
- **Fonts:** [Inter](https://rsms.me/inter/), [Noto Sans SC](https://fonts.google.com/noto/specimen/Noto+Sans+SC) (SIL OFL), and Kirk Mono (bundled upstream in GORP)
- Ported & tested on `SM-G990B2` (`r9q2`) by **Kuba** (`kubaklawiatura`)

## License

- Recovery code & modifications: **[GNU GPL v3.0 or later](LICENSE)**
- Linux kernel patches: **GNU GPL v2.0**

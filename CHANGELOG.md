# Changelog

All notable changes to the **GORP 1.0.4** unofficial port for **Samsung Galaxy S21 FE 5G (`SM-G990B2` / `r9q2`)**.

## `v1.0.4-r9q2` — 2026-12-29 (Initial Release)

### Added
- **Device configuration (`devices/r9q2.toml`):** Full hardware profile for `SM-G990B2` (`r9q2`, 1080×2340 @ 480 dpi, 96 MiB recovery partition, A-only layout, EFS backup list, timed haptics, `/dev/k250a` ownership).
- **Dedicated `r9q2` kernel (`5.4.274-gorp-r9q2`):**
  - Built from `r9q_eur_openx2_defconfig` with built-in touchscreen drivers (`INPUT_SEC_INPUT`, `TOUCHSCREEN_SLSI`, `TOUCHSCREEN_SYNAPTICS`).
  - Built `snvm.ko` (`CONFIG_STAR_K250A_LEGO=m`) loaded directly from the recovery ramdisk.
  - Disabled Samsung/Knox blockers (`CRYPTO_FIPS`, `SECURITY_DEFEX`, `FIVE`, `PROCA`, `UH`, `RKP`).
  - Skipped `free_initmem()` on `r9q`/`r9q2` to prevent early kernel panic.
  - Hard-enforced SELinux **Permissive** mode for recovery runtime tooling.
- **Live ZIP Device ID Switcher (`r9q` ↔ `r9q2`):**
  - Added a persistent toggle in *Settings* to switch `ro.product.*device` dynamically in `/dev/__properties__`.
  - Uses safe `AtomicU32` + `write_volatile` updates, `kLongFlag` guard, `MmapGuard`, and `FUTEX_WAKE`.
  - Defaults to `r9q` for out-of-the-box compatibility with existing `r9q`/`r9q2` ROM zips.
- **Unified USB gadget config (`configs/init.recovery.usb.r9q2.rc`):**
  - Replaces the base ramdisk USB script with a single-owner config supporting simultaneous **ADB + MTP** without gadget conflicts.
- **Portable build scripts (`scripts/`):** Added `env.sh`, `build-kernel-r9q2.sh`, and `build-gorp-r9q2.sh`.

### Checksums
- `GORP_1.0.4-r9q2.img`: `1e959516409c2c84ad60e5e011684162c801f4d42a6a3c81df36d1a8f6ab258a`
- `GORP_1.0.4-r9q2.tar.md5`: `6ee136aeb5033d19bcbc725b1e7677c98a1b1f7ab8f775332e038c9152757d9d`

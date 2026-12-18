# PROJECT_STATE
Status: build pipeline + overlay written and syntax-checked; NOT executed (Debian mirrors blocked in sandbox). No image exists.
Done: build/build.sh (deps,rootfs,kernel,image,validate,compress), chroot-setup.sh (Debian pkgs, LXDE, PortMaster zip), systemd session/firstboot units, nexus-switch, nexus-gaming (pygame launcher), extlinux, docs.
Missing/unverified: RK3326 kernel defconfig + RGB20S DTB name, U-Boot blobs (UBOOT_DIR), Wi-Fi/BT firmware, GPU (panfrost) accel, button mapping, boot splash/theme, PortMaster deps check, all runtime tests. Gaming UI untested on arm64/pygame.
Next: run on a host with deb.debian.org access; see NEXT_SESSION.md.
## Update: ROCKNIX findings (from github.com/ROCKNIX/distribution, verified by reading files)
- RGB20S DTS: rk3326-powkiddy-rgb20s.dts (includes rk3326-odroid-go.dtsi) -> copied to kernel/dts. Kernel config -> kernel/nexus_defconfig. Device patches -> kernel-patches/ (apply to Linux 7.1.2 commit 03e2778d, may fail: UNTESTED).
- Not yet resolved: generic ROCKNIX kernel patches (packages/linux/patches), U-Boot. ROCKNIX uses legacy hardkernel u-boot (ROCKNIX/hardkernel-uboot @2492a3e, rocknix_rk3326_defconfig) AND mainline u-boot v2025.10 rk3326-handheld_defconfig, with rkbin (rk3326_ddr_333MHz_v2.12, miniloader v1.40, bl31 v1.37) packed by projects/ROCKNIX/bootloader/rkhelper (idbloader + uboot.img + trust.img). Which one RGB20S needs is UNVERIFIED. Also ROCKNIX defconfig targets its own userspace (no Debian/systemd checks).
## Verified in sandbox (2026-12-17)
- U-Boot stage WORKS: mainline v2025.10 + ROCKNIX rk3326-handheld_defconfig compiled; rkbin pack (idbloader@0, uboot.img@16320, trust.img@24512 => card sectors 64/16384/24576) produced work/uboot.bin (16.7 MB). Build-verified only; NOT boot-verified.
- Kernel base: ROCKNIX uses chewitt/linux 05f7e89 (6.19.0) + patches 10-default, 20-rockchip, 30-rk3326. Result: 210/217 patches apply. 7 RGB20S-device patches FAIL (002 gpiolib legacy, 003 input-polldev, 004 input-drivers [joypad/buttons!], 008 esp8089 wifi, 023, 025, 034 px30s). Likely ROCKNIX HEAD drift or missing prerequisite; MUST be resolved or buttons/Wi-Fi may not work.
- Kernel NOT compiled yet (1 vCPU too slow; do it in GitHub Actions). DTB rk3326-powkiddy-rgb20s.dtb not yet built.
## CORRECTION (supersedes earlier "7 patches fail" note)
Correct kernel base for RK3326 is kernel.org Linux v7.1.2 (commit 03e2778d) + patches 10-default + 30-rk3326 ONLY (20-rockchip belongs to a different kernel and was removed).
Verified in sandbox: all 30 patches apply (23 clean, 7 with fuzz: 003,004,008,023,025,032,034). nexus_defconfig + `make prepare` OK. rk3326-powkiddy-rgb20s.dtb COMPILES (53 KB). Patched drivers compile: input-polldev, odroidgo2-joypad (buttons; CONFIG_JOYSTICK_ODROIDGO2=y), rk817_charger, rockchip_thermal, inno-dsidphy, clk-px30, rockchip-otp, gpiolib-of. ESP8089 Wi-Fi built as module (not individually compiled yet).
NOT done: full kernel Image/modules compile (needs hours on 1 vCPU -> GitHub Actions), Debian rootfs, image, any boot test.

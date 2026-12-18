# Layout (msdos, 7400 MB image, fits any 16 GB card)
Sector 64: idbloader.img | Sector 16384: u-boot.itb (RK3326 raw offsets - verify vs ROCKNIX RGB20S)
p1 FAT32 NEXUSBOOT 16MiB+512MB (Image, DTB, extlinux) | p2 ext4 nexusroot 5.6GB | p3 ext4 nexusdata (rest; grown on first boot) -> /data/roms
# Build (root, internet incl. deb.debian.org): fill build/config.env (DTB_NAME, UBOOT_DIR), add kernel/nexus_defconfig, then `sudo build/build.sh`
# Flash: write out/NEXUS-OS-RGB20S.img.xz with Rufus/balenaEtcher. Mode switch: `nexus-switch desktop|gaming` (restarts nexus-session.service, no reboot).

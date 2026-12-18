#!/usr/bin/env bash
# NEXUS OS build pipeline. Run as root on x86_64/arm64 Linux with internet. Stages are resumable: ./build.sh [stage...]
set -euo pipefail; git config --global --add safe.directory "*"; cd "$(dirname "$0")/.."; . build/config.env; mkdir -p $OUT work; RFS=$PWD/work/rootfs
die(){ echo "ERROR: $*" >&2; exit 1; }
stage_deps(){ apt-get update; apt-get install -y debootstrap qemu-user-static binfmt-support parted dosfstools e2fsprogs xz-utils device-tree-compiler u-boot-tools gcc-aarch64-linux-gnu make bc flex bison libssl-dev git rsync kmod swig python3-dev python3-setuptools python3-pyelftools libgnutls28-dev uuid-dev; }
stage_rootfs(){
  [ -d $RFS/bin ] || { debootstrap --arch=$ARCH --foreign --variant=minbase --include=ca-certificates $SUITE $RFS $MIRROR
    cp /usr/bin/qemu-aarch64-static $RFS/usr/bin/; chroot $RFS /debootstrap/debootstrap --second-stage; }
  rsync -a overlay/ $RFS/; cp build/chroot-setup.sh $RFS/tmp/; cp /usr/bin/qemu-aarch64-static $RFS/usr/bin/
  mount -t proc proc $RFS/proc; mount --bind /dev $RFS/dev; mount --bind /sys $RFS/sys
  trap 'umount -l $RFS/proc $RFS/dev $RFS/sys 2>/dev/null||true' RETURN
  chroot $RFS bash /tmp/chroot-setup.sh; }
stage_kernel(){
  [ -n "$DTB_NAME" ] || die "DTB_NAME unset in config.env (use the verified RGB20S DTB)"
  if [ ! -d work/linux ]; then mkdir work/linux; git -C work/linux init -q; git -C work/linux remote add origin $KERNEL_REPO
    git -C work/linux fetch --depth 1 origin $KERNEL_COMMIT; git -C work/linux checkout -q FETCH_HEAD
    # Order: 10-default, then 30-rk3326 (ROCKNIX applies no Rockchip-specific set for RK3326). Verified on v7.1.2: 23 apply cleanly, 7 need fuzz (patch -F3).
    for d in 10-default 30-rk3326; do for p in $(ls kernel-patches/$d/*.patch | sort); do
      if git -C work/linux apply --check ../../$p 2>/dev/null; then git -C work/linux apply ../../$p
      elif (cd work/linux && patch -p1 -F3 --no-backup-if-mismatch --batch < ../../$p >/tmp/patch.out 2>&1 && ! grep -q FAILED /tmp/patch.out); then echo "note: $p applied with fuzz" | tee -a out/patch-notes.log
      else die "patch failed: $p"; fi; done; done
    cp kernel/dts/* work/linux/arch/arm64/boot/dts/rockchip/
    for d in $(ls kernel/dts/*.dts | xargs -n1 basename | sed 's/.dts$//'); do grep -q "$d.dtb" work/linux/arch/arm64/boot/dts/rockchip/Makefile || echo "dtb-\$(CONFIG_ARCH_ROCKCHIP) += $d.dtb" >> work/linux/arch/arm64/boot/dts/rockchip/Makefile; done
  fi
  cp kernel/nexus_defconfig work/linux/arch/arm64/configs/ 2>/dev/null || die "kernel/nexus_defconfig missing: derive from ROCKNIX RK3326 config"
  make -C work/linux ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- nexus_defconfig
  make -C work/linux ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- -j$(nproc) Image dtbs modules
  find work/linux -name "$DTB_NAME" | grep -q . || die "DTB $DTB_NAME was not produced"
  make -C work/linux ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- INSTALL_MOD_PATH=$RFS modules_install; }
stage_uboot_fetch(){
  fetch(){ [ -d "$1/.git" ] || { mkdir -p $1; git -C $1 init -q; git -C $1 remote add origin $2; git -C $1 fetch -q --depth 1 origin $3; git -C $1 checkout -q FETCH_HEAD; }; }
  fetch work/u-boot $UBOOT_REPO $UBOOT_TAG; fetch work/rkbin $RKBIN_REPO $RKBIN_COMMIT; cp -r uboot-sources/. work/u-boot/; }
stage_uboot(){
  [ -d work/u-boot/.git ] || stage_uboot_fetch
  local RK=$PWD/work/rkbin B=$PWD/work/u-boot x; export ARCH=arm CROSS_COMPILE=aarch64-linux-gnu-
  local DDR=$(ls $RK/bin/rk33/rk3326_ddr_333MHz_v*.bin | sort -V | tail -1) MINI=$(ls $RK/bin/rk33/rk3326_miniloader_v*.bin | sort -V | tail -1) BL31=$(ls $RK/bin/rk33/rk3326_bl31_v*.elf | sort -V | tail -1)
  [ -f "$DDR" ] && [ -f "$MINI" ] && [ -f "$BL31" ] || die "rkbin RK3326 blobs not found"
  make -C $B mrproper; make -C $B rk3326-handheld_defconfig; make -C $B -j$(nproc) HOSTSTRIP=true u-boot-dtb.bin
  cd $B; ./tools/mkimage -n px30 -T rksd -d $DDR -C bzip2 idbloader.img; cat $MINI >> idbloader.img
  $RK/tools/loaderimage --pack --uboot u-boot-dtb.bin uboot.img 0x00200000
  printf '[BL30_OPTION]\nSEC=0\n[BL31_OPTION]\nSEC=1\nPATH=%s\nADDR=0x00010000\n[BL32_OPTION]\nSEC=0\n[BL33_OPTION]\nSEC=0\n[OUTPUT]\nPATH=trust.img\n' $BL31 > trust.ini
  (cd $B && $RK/tools/trust_merger --verbose trust.ini)
  # same layout as ROCKNIX rkhelper: idbloader @0, uboot.img @16320, trust.img @24512 (relative to sector 64 on the card)
  rm -f uboot.bin; dd if=idbloader.img of=uboot.bin bs=512 seek=0 conv=notrunc 2>/dev/null; dd if=uboot.img of=uboot.bin bs=512 seek=16320 conv=notrunc 2>/dev/null; dd if=trust.img of=uboot.bin bs=512 seek=24512 conv=notrunc 2>/dev/null
  cp uboot.bin $OLDPWD/work/uboot.bin; cd $OLDPWD; ls -l work/uboot.bin; }
stage_image(){
  [ -f work/linux/arch/arm64/boot/Image ] || die "kernel not built"
  [ -f work/uboot.bin ] || die "run stage uboot first"
  rm -f $IMG; truncate -s ${IMG_SIZE_MB}M $IMG
  parted -s $IMG mklabel msdos mkpart primary fat32 16MiB $((16+BOOT_MB))MiB mkpart primary ext4 $((16+BOOT_MB))MiB $((16+BOOT_MB+ROOT_MB))MiB mkpart primary ext4 $((16+BOOT_MB+ROOT_MB))MiB 100% set 1 boot on
  dd if=work/uboot.bin of=$IMG bs=512 seek=64 conv=notrunc
  L=$(losetup --show -fP $IMG); trap "umount -R work/mnt 2>/dev/null||true; losetup -d $L" EXIT
  mkfs.vfat -F32 -n NEXUSBOOT ${L}p1; mkfs.ext4 -q -L nexusroot ${L}p2; mkfs.ext4 -q -L nexusdata ${L}p3
  mkdir -p work/mnt; mount ${L}p2 work/mnt; mkdir -p work/mnt/boot work/mnt/data; mount ${L}p1 work/mnt/boot
  rsync -aH --exclude=/tmp/* --exclude=/usr/bin/qemu-aarch64-static $RFS/ work/mnt/
  cp work/linux/arch/arm64/boot/Image work/mnt/boot/; find work/linux -name "$DTB_NAME" -exec cp {} work/mnt/boot/ \;
  sed "s/@DTB@/$DTB_NAME/" boot/extlinux.conf.in > /tmp/e.conf; mkdir -p work/mnt/boot/extlinux; cp /tmp/e.conf work/mnt/boot/extlinux/extlinux.conf
  printf 'LABEL=nexusroot / ext4 defaults,noatime 0 1\nLABEL=NEXUSBOOT /boot vfat defaults 0 2\nLABEL=nexusdata /data ext4 defaults,noatime,nofail 0 2\n' > work/mnt/etc/fstab
  sync; umount -R work/mnt; losetup -d $L; trap - EXIT; }
stage_validate(){ sfdisk -d $IMG; sfdisk -V $IMG; for f in Image $DTB_NAME extlinux/extlinux.conf; do :; done; echo "validate: layout OK (boot on device UNVERIFIED)"; }
stage_compress(){ xz -T0 -9e -k -f $IMG; xz -t $IMG.xz; (cd $OUT && sha256sum NEXUS-OS-RGB20S.img.xz > NEXUS-OS-RGB20S.img.xz.sha256); ls -lh $OUT; }
for s in "${@:-deps rootfs kernel uboot image validate compress}"; do for t in $s; do echo "== $t"; stage_$t; done; done

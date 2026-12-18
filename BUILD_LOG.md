# BUILD_LOG
1. Env probe (uname, free, df, tool check, curl to mirrors) - done.
2. apt-get install debootstrap qemu-user-static parted fdisk dosfstools device-tree-compiler u-boot-tools mtools binfmt-support gcc-aarch64-linux-gnu - OK.
3. Mirror probes: all Debian mirrors FAIL (network allowlist). debuerreotype rootfs URL 404.
- Wrote build pipeline; static checks only (bash -n, py_compile). Debian mirrors still blocked.
- Pulled RGB20S dts/defconfig/patches from ROCKNIX; updated config.env/build.sh kernel stage (bash -n OK, not run).
- uboot stage built+packed OK in sandbox; kernel patches tested on chewitt 6.19.0 (210 ok / 7 fail).
- Fixed kernel base to 7.1.2 (all 30 patches apply, 7 w/ fuzz); DTB + patched drivers compile in sandbox.

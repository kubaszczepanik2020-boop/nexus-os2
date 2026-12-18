# TECHNICAL_DECISIONS
- Build host: x86_64 + qemu-user-static + debootstrap --foreign/second-stage (no native arm64).
- Base: Debian bookworm arm64 (per spec). No substitution without justification.
- Rejected: Ubuntu arm64 as substitute (ports.ubuntu.com also blocked; spec forbids silent swap).
- Kernel/bootloader: must come from RK3326 sources (ROCKNIX/Batocera refs, u-boot) - fetch via GitHub if reachable; single vCPU makes kernel build ~hours.

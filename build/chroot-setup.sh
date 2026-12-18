#!/bin/bash
set -euo pipefail; export DEBIAN_FRONTEND=noninteractive
cat > /etc/apt/sources.list <<L
deb https://deb.debian.org/debian bookworm main contrib non-free-firmware
deb https://deb.debian.org/debian-security bookworm-security main non-free-firmware
L
apt-get update
apt-get install -y --no-install-recommends systemd systemd-sysv udev dbus sudo e2fsprogs fdisk parted \
  network-manager wpasupplicant iw firmware-misc-nonfree firmware-brcm80211 bluez alsa-utils \
  xserver-xorg-core xserver-xorg-input-evdev xinit x11-xserver-utils openbox lxde-core lxterminal pcmanfm lxappearance lxsession \
  python3 python3-pygame python3-evdev retroarch libretro-core-info unzip curl ca-certificates python3-pip \
  libsdl2-2.0-0 libsdl2-image-2.0-0 libsdl2-mixer-2.0-0 zenity htop
useradd -m -s /bin/bash -G audio,video,input,render,netdev,sudo nexus || true
echo 'nexus:nexus' | chpasswd; echo 'nexus ALL=(ALL) NOPASSWD: /usr/bin/systemctl' > /etc/sudoers.d/nexus
echo nexus-rgb20s > /etc/hostname; mkdir -p /data /roms /var/lib/nexus; echo gaming > /var/lib/nexus/mode
# PortMaster: official release zip; install into /roms/ports
mkdir -p /roms/ports /opt/portmaster; curl -fsSL https://github.com/PortsMaster/PortMaster-GUI/releases/latest/download/PortMaster.zip -o /tmp/pm.zip
unzip -q -o /tmp/pm.zip -d /roms/ports; chown -R nexus:nexus /roms /opt/portmaster
systemctl enable nexus-session.service nexus-firstboot.service NetworkManager
systemctl disable getty@tty1.service || true
apt-get clean; rm -rf /var/lib/apt/lists/* /tmp/*

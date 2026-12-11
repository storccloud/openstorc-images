#!/bin/sh
# Runs as root inside the image during the build. Installs what every OpenStorc
# image carries; STORC_LAYOUT=lvm adds storc-disk.
set -eu

: "${STORC_LAYOUT:?}" "${STORC_FAMILY:?}"
SRC=/tmp/storc-guest
export DEBIAN_FRONTEND=noninteractive

apt-get update
apt-get install -y --no-install-recommends \
  cloud-init cloud-guest-utils qemu-guest-agent
[ "$STORC_LAYOUT" = lvm ] && apt-get install -y --no-install-recommends lvm2
# Debian (ifupdown): cloud-init writes the Proxmox nameserver as dns-nameservers in
# interfaces.d/50-cloud-init; only resolvconf turns that into /etc/resolv.conf.
# Last apt step: it takes over /etc/resolv.conf.
if [ "$STORC_FAMILY" = debian ]; then
  apt-get install -y --no-install-recommends resolvconf
fi

# cloud-init: the Proxmox datasources only.
install -d /etc/cloud/cloud.cfg.d
install -m 0644 "$SRC/cloud.cfg.d/90-storc.cfg" /etc/cloud/cloud.cfg.d/

# journald capped; sshd keys only.
install -d /etc/systemd/journald.conf.d /etc/ssh/sshd_config.d
install -m 0644 "$SRC/journald.conf.d/90-storc.conf" /etc/systemd/journald.conf.d/
install -m 0644 "$SRC/sshd_config.d/01-storc.conf" /etc/ssh/sshd_config.d/

# Serial console: the panel's console speaks to ttyS0 (Proxmox vga serial0).
sed -i 's/^GRUB_CMDLINE_LINUX_DEFAULT=.*/GRUB_CMDLINE_LINUX_DEFAULT=""/' /etc/default/grub
sed -i 's/^GRUB_CMDLINE_LINUX=.*/GRUB_CMDLINE_LINUX="console=tty0 console=ttyS0,115200n8"/' /etc/default/grub
grep -q '^GRUB_TERMINAL=' /etc/default/grub || echo 'GRUB_TERMINAL="console serial"' >> /etc/default/grub
grep -q '^GRUB_SERIAL_COMMAND=' /etc/default/grub || \
  echo 'GRUB_SERIAL_COMMAND="serial --unit=0 --speed=115200"' >> /etc/default/grub
update-grub
systemctl enable serial-getty@ttyS0.service

systemctl enable qemu-guest-agent.service 2>/dev/null || true   # static unit on some releases

if [ "$STORC_LAYOUT" = lvm ]; then
  install -m 0755 "$SRC/storc-disk" /usr/local/sbin/storc-disk
  install -m 0644 "$SRC/systemd/storc-disk.service" /etc/systemd/system/
  install -m 0644 "$SRC/cloud.cfg.d/91-storc-lvm.cfg" /etc/cloud/cloud.cfg.d/
  systemctl enable storc-disk.service
fi

# Dual-homed routing hook: added once its source and licence are settled
# (see README, "Open points").
if [ -f "$SRC/storc-guest-net" ]; then
  install -m 0755 "$SRC/storc-guest-net" /usr/local/sbin/storc-guest-net
  install -d /var/lib/cloud/scripts/per-boot
  printf '#!/bin/sh\nexec /usr/local/sbin/storc-guest-net\n' > /var/lib/cloud/scripts/per-boot/storc-guest-net
  chmod 0755 /var/lib/cloud/scripts/per-boot/storc-guest-net
fi

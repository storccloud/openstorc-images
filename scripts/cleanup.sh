#!/bin/sh
# Runs as root last in the build. Removes what the installer and the build left,
# so every clone starts as a new machine and cloud-init owns its network.
# The build user itself is removed by Packer's shutdown command.
set -eu
export DEBIAN_FRONTEND=noninteractive

# Installer leftovers that would override cloud-init.
#   Ubuntu: subiquity's cloud-init settings and netplan file (they can disable
#   cloud-init's network config, so Proxmox ipconfig would be ignored).
rm -f /etc/cloud/cloud.cfg.d/99-installer.cfg \
      /etc/cloud/cloud.cfg.d/90-installer-network.cfg \
      /etc/cloud/cloud.cfg.d/subiquity-disable-cloudinit-networking.cfg \
      /etc/cloud/cloud-init.disabled \
      /etc/netplan/00-installer-config.yaml \
      /etc/netplan/50-cloud-init.yaml
#   Debian: the installer's DHCP stanza in /etc/network/interfaces; cloud-init
#   writes interfaces.d/50-cloud-init on every clone. lo stays out of this file:
#   cloud-init's lo stanza carries the nameservers, and ifupdown ignores a second
#   lo stanza, so a lo here would leave the clone without DNS.
if [ -f /etc/network/interfaces ]; then
  cat > /etc/network/interfaces <<'EOF'
# Interfaces are written by cloud-init (interfaces.d/50-cloud-init).
source /etc/network/interfaces.d/*
EOF
fi
#   The build's nameserver (QEMU user network) and the installer's SSH setting
#   (Ubuntu autoinstall allow-pw writes PasswordAuthentication yes).
rm -f /etc/resolvconf/resolv.conf.d/original \
      /etc/ssh/sshd_config.d/50-cloud-init.conf

apt-get -y autoremove --purge
apt-get clean
rm -rf /var/lib/apt/lists/*

# cloud-init runs again on the clone. Nothing of ours lives under /var/lib/cloud
# except the per-boot wrapper, so it is put back after the clean.
hook=/var/lib/cloud/scripts/per-boot/storc-guest-net
keep=""; [ -f "$hook" ] && keep="$(cat "$hook")"
cloud-init clean --logs
if [ -n "$keep" ]; then
  install -d "$(dirname "$hook")"; printf '%s\n' "$keep" > "$hook"; chmod 0755 "$hook"
fi

# A new identity per clone.
truncate -s 0 /etc/machine-id
rm -f /var/lib/dbus/machine-id
ln -s /etc/machine-id /var/lib/dbus/machine-id
rm -f /etc/ssh/ssh_host_*
echo localhost > /etc/hostname
rm -f /var/lib/systemd/random-seed

# Logs, history, temp files.
find /var/log -type f -exec truncate -s 0 {} +
rm -rf /tmp/* /var/tmp/* /root/.bash_history

# Unused blocks back to the qcow2 (disk_discard = unmap), so the image compresses.
fstrim -av || true
sync

# OpenStorc images

Guest images for OpenStorc regions: Linux server templates that the region
executor clones for customer servers. Built with Packer's `qemu` builder from the
distributions' installer ISOs, published as compressed qcow2 files on GitHub
Releases, imported on every Proxmox VE node by the OpenStorc install kit
(`deploy/ansible/roles/pve_templates`, list `guest_templates`).

> Status: scaffold. Nothing has been built yet; the values marked `verify` in
> `images/*.pkrvars.hcl` and the installer files must be checked on the first build.

## Images

| Slug | Distribution | Disk layout |
|---|---|---|
| `ubuntu-24.04` | Ubuntu 24.04 LTS | one root partition |
| `ubuntu-24.04-lvm` | Ubuntu 24.04 LTS | `/boot` + LVM (VG `storc`, LV `root`) |
| `debian-12` | Debian 12 | one root partition |
| `debian-12-lvm` | Debian 12 | `/boot` + LVM |
| `debian-13` | Debian 13 | one root partition |
| `debian-13-lvm` | Debian 13 | `/boot` + LVM |

Every image: SeaBIOS boot (GPT with a `bios_grub` partition), the distribution's
default file system, cloud-init (NoCloud / ConfigDrive, as Proxmox writes it),
`qemu-guest-agent`, a serial console on `ttyS0`, journald capped at 1 GB, no
password SSH login, no users. Users, keys, addresses and the host name come from
cloud-init on every clone.

The LVM images also carry `storc-disk`, which grows the disk on every boot and,
on the first boot, either gives the whole disk to `/` or splits off `/data`. See
[docs/disk-layout.md](docs/disk-layout.md).

## Layout

```text
packer/      the Packer template (one qemu source, variables, the build)
images/      one variables file per distribution release
installer/   Ubuntu autoinstall and Debian preseed files, plain and LVM
guest/       files installed into every image (cloud-init, journald, sshd, storc-disk)
scripts/     provisioning and cleanup, run inside the image during the build
docs/        the disk layout contract
```

## Build

On x86_64 Linux with KVM (`/dev/kvm`), Packer and QEMU:

```bash
make build IMAGE=ubuntu-24.04 LAYOUT=lvm
```

The result is `dist/ubuntu-24.04-lvm.qcow2` and its `.sha256`. On an ARM Mac the
x86 build runs without acceleration and is not supported; use CI or a Linux host.

## Release

Pushing a tag `v*` builds all six images on GitHub Actions and attaches them,
with `SHA256SUMS`, to a GitHub Release. The install kit points `url` and `sha256`
of each `guest_templates` entry at that release.

## Open points

- **Dual-homed routing hook** (`storc-guest-net`): a VM with a public and a
  private leg gets two default routes from Proxmox cloud-init and needs a boot
  hook to fix them. The hook exists in the storc agent repository, which has no
  licence file; it enters this repository once its licence is settled.
  `scripts/provision.sh` installs it when `guest/storc-guest-net` is present.
- **The `sku=storc-data` SMBIOS value** must be written by the control plane's
  executor when the customer asks for `/data` (docs/disk-layout.md).
- The values marked `verify` (ISO URLs, boot key sequences, curtin LV size).

## License

Apache-2.0.

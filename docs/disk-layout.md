# Disk layout

The contract between the LVM images and the control plane. The plain images have
one root partition that cloud-init grows to the whole disk; nothing below applies
to them.

## In the template

```text
sda1   1 MiB   bios_grub
sda2   1 GiB   /boot (distribution default file system)
sda3   rest    LVM PV → VG "storc" → LV "root" (/), filling the VG
```

The template disk is small (10 GB) so that every package can be cloned from it:
the executor only grows a disk, never shrinks one.

## The one question

When the customer picks an LVM image, the panel asks one question: separate
`/data`? The answer reaches the guest through SMBIOS type 1, which the executor
writes into the VM's `smbios1`:

| `smbios1` | Guest reads | Meaning |
|---|---|---|
| `sku=storc-data` | `/sys/class/dmi/id/product_sku` | split off `/data` |
| anything else, or nothing | | `/` takes the disk |

## What `storc-disk` does

Every boot: grow the LVM partition and the PV to the disk (`growpart`, `pvresize`).

First boot, no `/data` asked: `/` takes all of the VG.

First boot, `/data` asked (sizes from the VG size):

| | Rule |
|---|---|
| `/` | 25 % of the disk, at least 20 GB, at most 80 GB |
| free in the VG | 10 %, at most 20 GB (snapshots, growing `/` later) |
| `/data` | the rest, distribution default file system, mounted with `nofail` |

If `/data` would end up smaller than 5 GB, the split is skipped and `/` takes the
disk.

| Package disk | `/` | free | `/data` |
|---|---|---|---|
| 40 GB | 20 | 4 | 16 |
| 80 GB | 20 | 8 | 52 |
| 160 GB | 40 | 16 | 104 |
| 240 GB | 60 | 20 | 160 |
| 400 GB | 80 | 20 | 300 |
| 640 GB | 80 | 20 | 540 |

(GB, the 1 GB `/boot` left out.)

Later boots: only the space the disk gained (the package was grown) is handed
out, to the volume that took "the rest" (`/data` if it exists, else `/`); with
`/data`, the free share grows with the disk up to its cap. Free space already in
the VG is never taken: it belongs to the customer. Nothing is ever shrunk.

The choice and the VG size are recorded in `/var/lib/storc/disk-layout`; a
first boot cut short is finished on the next one. After that the customer owns
the layout: `lvextend`, `lvcreate` and the free space in the VG are theirs.

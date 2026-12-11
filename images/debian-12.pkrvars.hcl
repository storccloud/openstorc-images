image  = "debian-12"
family = "debian"
# verify: Debian 12 is no longer "current"; its netinst ISOs live under
# cdimage.debian.org/cdimage/archive/<12.x.y>/amd64/iso-cd/. Pin the last point release.
iso_url      = "https://cdimage.debian.org/cdimage/archive/12.15.0/amd64/iso-cd/debian-12.15.0-amd64-netinst.iso"
iso_checksum = "file:https://cdimage.debian.org/cdimage/archive/12.15.0/amd64/iso-cd/SHA256SUMS"

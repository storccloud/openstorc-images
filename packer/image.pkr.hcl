locals {
  # Repository root; every other path hangs off it.
  repo       = dirname(abspath(path.root))
  name       = var.layout == "lvm" ? "${var.image}-lvm" : var.image
  build_user = "storc-build"

  installer_vars = {
    build_user          = local.build_user
    build_password_hash = bcrypt(var.build_password)
  }

  # What the installer fetches from Packer's HTTP server.
  http_content = var.family == "ubuntu" ? {
    "/meta-data" = ""
    "/user-data" = templatefile("${local.repo}/installer/ubuntu/user-data-${var.layout}.pkrtpl", local.installer_vars)
    } : {
    "/preseed.cfg" = templatefile("${local.repo}/installer/debian/preseed-${var.layout}.pkrtpl", local.installer_vars)
  }

  # SeaBIOS boot of each installer ISO. verify: the key sequences on the first build.
  boot_command = {
    # Ubuntu live server: GRUB menu → command line.
    ubuntu = [
      "<wait5>c<wait>",
      "linux /casper/vmlinuz autoinstall 'ds=nocloud;s=http://{{ .HTTPIP }}:{{ .HTTPPort }}/' console=ttyS0,115200 ---<enter><wait>",
      "initrd /casper/initrd<enter><wait>",
      "boot<enter>",
    ]
    # Debian netinst: isolinux menu → boot prompt.
    debian = [
      "<wait5><esc><wait>",
      "auto url=http://{{ .HTTPIP }}:{{ .HTTPPort }}/preseed.cfg priority=critical ",
      "interface=auto netcfg/get_hostname=debian netcfg/get_domain=localdomain<enter>",
    ]
  }
}

source "qemu" "image" {
  iso_url      = var.iso_url
  iso_checksum = var.iso_checksum

  # i440fx + SeaBIOS: what Proxmox VE gives a VM by default.
  machine_type   = "pc"
  accelerator    = var.accelerator
  cpus           = 2
  memory         = 2048
  headless       = var.headless
  disk_size      = var.disk_size
  disk_interface = "virtio-scsi"
  disk_discard   = "unmap"
  format         = "qcow2"
  net_device     = "virtio-net"

  http_content = local.http_content
  boot_wait    = "5s"
  boot_command = local.boot_command[var.family]

  ssh_username = local.build_user
  ssh_password = var.build_password
  ssh_timeout  = "60m"
  # The installer's own SSH answers (and refuses us) until the installed system boots.
  ssh_handshake_attempts = 200

  # The build user leaves with the shutdown: userdel -f works while it is logged in.
  shutdown_command = "sudo sh -c 'rm -f /etc/sudoers.d/${local.build_user}; userdel -rf ${local.build_user}; sync; shutdown -P now'"
  shutdown_timeout = "10m"

  output_directory = "output/${local.name}"
  vm_name          = "${local.name}.qcow2"
}

build {
  name    = "openstorc-image"
  sources = ["source.qemu.image"]

  # A directory upload with a trailing slash needs the target to exist.
  provisioner "shell" {
    inline = ["mkdir -p /tmp/storc-guest"]
  }

  provisioner "file" {
    source      = "${local.repo}/guest/"
    destination = "/tmp/storc-guest"
  }

  provisioner "shell" {
    # {{ .Vars }} carries env below; given to sudo, it survives sudo's env_reset.
    execute_command = "sudo {{ .Vars }} sh -eu '{{ .Path }}'"
    env = {
      STORC_LAYOUT = var.layout
      STORC_FAMILY = var.family
    }
    scripts = [
      "${local.repo}/scripts/provision.sh",
      "${local.repo}/scripts/cleanup.sh",
    ]
  }

  # A compressed copy and its checksum are what gets released.
  post-processor "shell-local" {
    inline = [
      "mkdir -p dist",
      "qemu-img convert -c -O qcow2 output/${local.name}/${local.name}.qcow2 dist/${local.name}.qcow2",
      "cd dist && sha256sum ${local.name}.qcow2 > ${local.name}.qcow2.sha256",
    ]
  }
}

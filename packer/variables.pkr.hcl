variable "image" {
  type        = string
  description = "Image slug without the layout suffix, e.g. ubuntu-24.04."
}

variable "family" {
  type        = string
  description = "Installer family: ubuntu (autoinstall) or debian (preseed)."
  validation {
    condition     = contains(["ubuntu", "debian"], var.family)
    error_message = "The family must be ubuntu or debian."
  }
}

variable "layout" {
  type        = string
  default     = "plain"
  description = "plain: one root partition. lvm: /boot + VG storc with LV root."
  validation {
    condition     = contains(["plain", "lvm"], var.layout)
    error_message = "The layout must be plain or lvm."
  }
}

variable "iso_url" {
  type = string
}

variable "iso_checksum" {
  type        = string
  description = "sha256:<hex> or file:<URL of the SHA256SUMS file>."
}

variable "build_password" {
  type        = string
  sensitive   = true
  description = "Password of the build user; generated per build, deleted with the user."
}

variable "disk_size" {
  type        = string
  default     = "10G"
  description = "Template disk. Must stay below the smallest package disk and below the 20 GB minimum root."
}

variable "headless" {
  type    = bool
  default = true
}

variable "accelerator" {
  type    = string
  default = "kvm"
}

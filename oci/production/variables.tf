variable "oci_config_profile" {
  description = "Profile in ~/.oci/config used for authentication"
  type        = string
  default     = "DEFAULT"
}

variable "region" {
  description = "OCI region (the tenancy's home region, required for the compartment)"
  type        = string
}

# Set in secrets.auto.tfvars (gitignored)
variable "tenancy_ocid" {
  description = "Tenancy OCID; the compartment is created under the tenancy root"
  type        = string
  sensitive   = true
}

# Set in secrets.auto.tfvars (gitignored)
variable "ssh_public_keys" {
  description = "SSH public keys for the fauzan user: the same keys as vm-01's authorized_keys (Fauzan's Mac + the GitHub Actions deploy key)"
  type        = list(string)

  validation {
    condition     = length(var.ssh_public_keys) > 0
    error_message = "At least one SSH public key is required."
  }
}

variable "ssh_source" {
  description = "CIDR allowed to reach SSH (22/tcp). 0.0.0.0/0 matches the Azure NSG; GitHub Actions deploys over SSH."
  type        = string
  default     = "0.0.0.0/0"
}

variable "cloudflare_ip_ranges" {
  description = "Cloudflare IPv4 ranges allowed to reach 80/443 (source: https://www.cloudflare.com/ips-v4)"
  type        = list(string)
}

variable "vcn_cidr" {
  description = "VCN address space"
  type        = string
  default     = "10.2.0.0/16"
}

variable "public_subnet_cidr" {
  description = "Public subnet for the instance"
  type        = string
  default     = "10.2.1.0/24"
}

# Always Free covers 3,000 OCPU-hours and 18,000 GB-hours of A1 per month
# (4 OCPU / 24 GB). Oracle reportedly cut that to 2 / 12 in Aug 2026, so stay
# at or under 2 / 12 to be free under either.
variable "ocpus" {
  description = "A1 OCPUs (Always Free: keep <= 2)"
  type        = number
  default     = 2

  validation {
    condition     = var.ocpus >= 1 && var.ocpus <= 2
    error_message = "Keep ocpus between 1 and 2 to stay within Always Free."
  }
}

variable "memory_in_gbs" {
  description = "A1 memory in GB (Always Free: keep <= 12)"
  type        = number
  default     = 12

  validation {
    condition     = var.memory_in_gbs >= 1 && var.memory_in_gbs <= 12
    error_message = "Keep memory_in_gbs at or under 12 to stay within Always Free."
  }
}

variable "boot_volume_size_in_gbs" {
  description = "Boot volume size (Always Free covers 200 GB of block storage in total)"
  type        = number
  default     = 50

  validation {
    condition     = var.boot_volume_size_in_gbs >= 50 && var.boot_volume_size_in_gbs <= 200
    error_message = "Boot volume must be 50-200 GB (OCI minimum is 50, Always Free total is 200)."
  }
}

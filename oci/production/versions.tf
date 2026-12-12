terraform {
  required_version = ">= 1.5.7"

  required_providers {
    oci = {
      source  = "oracle/oci"
      version = "~> 9.16"
    }
  }

  # Local state, like cloudflare/: terraform.tfstate stays in this directory
  # and is gitignored. Back it up; it is the only record of these resources.
}

# Auth comes from ~/.oci/config (API key of the named profile).
provider "oci" {
  config_file_profile = var.oci_config_profile
  region              = var.region
}

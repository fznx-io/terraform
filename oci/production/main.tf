locals {
  tags = {
    project     = "fznx.io"
    environment = "production"
    managed_by  = "terraform"
  }

  cloudflare_web_rules = flatten([
    for cidr in var.cloudflare_ip_ranges : [
      for port in [80, 443] : { cidr = cidr, port = port }
    ]
  ])
}

# Compartment
# enable_delete is left false: `terraform destroy` removes it from state but
# keeps the (empty) compartment in OCI, so a destroy can't take a compartment
# with resources Terraform doesn't know about.
resource "oci_identity_compartment" "production" {
  compartment_id = var.tenancy_ocid
  name           = "fznx-production"
  description    = "fznx.io production (Always Free A1 host)"
  freeform_tags  = local.tags
}

data "oci_identity_availability_domains" "ads" {
  compartment_id = var.tenancy_ocid
}

# Network
resource "oci_core_vcn" "main" {
  compartment_id = oci_identity_compartment.production.id
  cidr_blocks    = [var.vcn_cidr]
  display_name   = "fznx-vcn"
  dns_label      = "fznx"
  freeform_tags  = local.tags
}

resource "oci_core_internet_gateway" "main" {
  compartment_id = oci_identity_compartment.production.id
  vcn_id         = oci_core_vcn.main.id
  display_name   = "fznx-igw"
  enabled        = true
  freeform_tags  = local.tags
}

resource "oci_core_route_table" "public" {
  compartment_id = oci_identity_compartment.production.id
  vcn_id         = oci_core_vcn.main.id
  display_name   = "fznx-public-rt"
  freeform_tags  = local.tags

  route_rules {
    destination       = "0.0.0.0/0"
    destination_type  = "CIDR_BLOCK"
    network_entity_id = oci_core_internet_gateway.main.id
  }
}

# Mirrors the Azure NSG: SSH from var.ssh_source, 80/443 only from Cloudflare.
# 3000/8000 (the containers) are deliberately not opened.
resource "oci_core_security_list" "public" {
  compartment_id = oci_identity_compartment.production.id
  vcn_id         = oci_core_vcn.main.id
  display_name   = "fznx-public-sl"
  freeform_tags  = local.tags

  egress_security_rules {
    description = "All outbound"
    destination = "0.0.0.0/0"
    protocol    = "all"
  }

  ingress_security_rules {
    description = "SSH"
    protocol    = "6"
    source      = var.ssh_source

    tcp_options {
      min = 22
      max = 22
    }
  }

  # Path MTU discovery (fragmentation needed)
  ingress_security_rules {
    description = "ICMP fragmentation needed (path MTU)"
    protocol    = "1"
    source      = "0.0.0.0/0"

    icmp_options {
      type = 3
      code = 4
    }
  }

  dynamic "ingress_security_rules" {
    for_each = local.cloudflare_web_rules
    content {
      description = "Cloudflare ${ingress_security_rules.value.port}/tcp"
      protocol    = "6"
      source      = ingress_security_rules.value.cidr

      tcp_options {
        min = ingress_security_rules.value.port
        max = ingress_security_rules.value.port
      }
    }
  }
}

resource "oci_core_subnet" "public" {
  compartment_id             = oci_identity_compartment.production.id
  vcn_id                     = oci_core_vcn.main.id
  cidr_block                 = var.public_subnet_cidr
  display_name               = "fznx-public"
  dns_label                  = "public"
  route_table_id             = oci_core_route_table.public.id
  security_list_ids          = [oci_core_security_list.public.id]
  prohibit_public_ip_on_vnic = false
  freeform_tags              = local.tags
}

# Compute
# Newest Canonical Ubuntu 24.04 aarch64 image that supports A1.Flex. Only
# read at creation: source_id is ignored below, so a newer image never
# replaces the instance.
data "oci_core_images" "ubuntu_2404_arm" {
  compartment_id           = var.tenancy_ocid
  operating_system         = "Canonical Ubuntu"
  operating_system_version = "24.04"
  shape                    = "VM.Standard.A1.Flex"
  sort_by                  = "TIMECREATED"
  sort_order               = "DESC"

  filter {
    name   = "display_name"
    values = ["^Canonical-Ubuntu-24\\.04-aarch64-"]
    regex  = true
  }
}

resource "oci_core_instance" "fznx_01" {
  availability_domain = data.oci_identity_availability_domains.ads.availability_domains[0].name
  compartment_id      = oci_identity_compartment.production.id
  display_name        = "fznx-01"
  shape               = "VM.Standard.A1.Flex"
  freeform_tags       = local.tags

  shape_config {
    ocpus         = var.ocpus
    memory_in_gbs = var.memory_in_gbs
  }

  source_details {
    source_type             = "image"
    source_id               = data.oci_core_images.ubuntu_2404_arm.images[0].id
    boot_volume_size_in_gbs = var.boot_volume_size_in_gbs
    # Balanced (10 VPUs/GB), the OCI default and the Always Free level. Higher
    # Performance Units are billed per GB-month even inside the free 200 GB.
    boot_volume_vpus_per_gb = "10"
  }

  # The public IP is the reserved one below, attached to this VNIC's
  # primary private IP, so no ephemeral IP here.
  create_vnic_details {
    subnet_id        = oci_core_subnet.public.id
    assign_public_ip = false
    hostname_label   = "fznx-01"
    display_name     = "fznx-01-vnic"
  }

  metadata = {
    ssh_authorized_keys = join("\n", var.ssh_public_keys)
    user_data = base64encode(templatefile("${path.module}/cloud-init.yaml.tftpl", {
      ssh_public_keys = var.ssh_public_keys
    }))
  }

  preserve_boot_volume = false

  # source_id and user_data both force a new instance but only matter at
  # first boot. Ignoring them keeps a newer image or a cloud-init edit from
  # destroying the live host; rebuild on purpose with
  # `terraform apply -replace=oci_core_instance.fznx_01`.
  lifecycle {
    ignore_changes = [
      source_details[0].source_id,
      metadata["user_data"],
    ]
  }
}

# Reserved public IP: survives instance recreation (Cloudflare's A record and
# DEPLOY_HOST don't change). The OCI price list has no public IP SKU, so it
# is not billed.
data "oci_core_vnic_attachments" "fznx_01" {
  compartment_id = oci_identity_compartment.production.id
  instance_id    = oci_core_instance.fznx_01.id
}

data "oci_core_private_ips" "fznx_01" {
  vnic_id = data.oci_core_vnic_attachments.fznx_01.vnic_attachments[0].vnic_id
}

resource "oci_core_public_ip" "fznx_01" {
  compartment_id = oci_identity_compartment.production.id
  lifetime       = "RESERVED"
  display_name   = "fznx-01-ip"
  private_ip_id  = data.oci_core_private_ips.fznx_01.private_ips[0].id
  freeform_tags  = local.tags
}

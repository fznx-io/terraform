output "public_ip" {
  description = "Reserved public IP of fznx-01 (Cloudflare origin and DEPLOY_HOST)"
  value       = oci_core_public_ip.fznx_01.ip_address
}

output "instance_ocid" {
  description = "OCID of fznx-01"
  value       = oci_core_instance.fznx_01.id
}

output "image" {
  description = "Image fznx-01 was planned with (newest Ubuntu 24.04 aarch64)"
  value       = data.oci_core_images.ubuntu_2404_arm.images[0].display_name
}

region = "ap-batam-1"

# The whole Always Free allowance (docs checked 2026-12-12, see variables.tf):
# A1 2 OCPU / 12 GB, 200 GB block storage, all on this one instance.
ocpus                   = 2
memory_in_gbs           = 12
boot_volume_size_in_gbs = 200

# Same list as azure/production (origin lock: only Cloudflare reaches 80/443)
cloudflare_ip_ranges = [
  "173.245.48.0/20",
  "103.21.244.0/22",
  "103.22.200.0/22",
  "103.31.4.0/22",
  "141.101.64.0/18",
  "108.162.192.0/18",
  "190.93.240.0/20",
  "188.114.96.0/20",
  "197.234.240.0/22",
  "198.41.128.0/17",
  "162.158.0.0/15",
  "104.16.0.0/13",
  "104.24.0.0/14",
  "172.64.0.0/13",
  "131.0.72.0/22",
]

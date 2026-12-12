# OCI has no hard spending cap: budgets (budget.tf) only alert. Quotas are the
# closest thing to a limit. They stop anything beyond Always Free from being
# created anywhere in the tenancy:
#   - compute: only A1, at most 2 OCPU / 12 GB (all other shapes, GPUs and the
#     E2.1.Micro are zeroed)
#   - block storage: at most 200 GB total (boot + block volumes)
#   - volume backups: at most 5, the free-backup-count allowance (backup.tf)
# fznx-01 uses exactly 2 / 12 / 200, so resizing it up or adding a volume is
# refused until these are raised on purpose.
resource "oci_limits_quota" "always_free" {
  compartment_id = var.tenancy_ocid
  name           = "always-free-only"
  description    = "Cap compute and block storage at the Always Free allowance"
  freeform_tags  = local.tags

  statements = [
    "zero compute-core quotas in tenancy",
    "zero compute-memory quotas in tenancy",
    "set compute-core quota standard-a1-core-count to ${var.ocpus} in tenancy",
    "set compute-memory quota standard-a1-memory-count to ${var.memory_in_gbs} in tenancy",
    "set block-storage quota total-storage-gb to ${var.boot_volume_size_in_gbs} in tenancy",
    "set block-storage quota backup-count to 5 in tenancy",
  ]
}

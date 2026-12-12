# Boot volume backups for fznx-01, inside Always Free (5 volume backups per
# tenancy, the free-backup-count limit). A1 capacity in Batam is scarce, so a
# backup restored into the existing instance (boot volume replace) is the
# realistic recovery path.
#
# Two incremental schedules:
#   - daily at 03:00 UTC (10:00 WIB), kept 47 hours  -> at most 2 at a time
#   - weekly, Wednesday 15:00 UTC (22:00 WIB), kept 13 days -> at most 2 at a time
# Each retention is one hour short of two periods, so the oldest copy has
# already expired when the next one starts: never more than 4 in total, which
# leaves one free slot for a manual backup before a risky change. The quota in
# quotas.tf caps backups at 5, so a sixth fails instead of being billed.
resource "oci_core_volume_backup_policy" "boot" {
  compartment_id = oci_identity_compartment.production.id
  display_name   = "fznx-01-boot-daily2-weekly2"
  freeform_tags  = local.tags

  schedules {
    backup_type       = "INCREMENTAL"
    period            = "ONE_DAY"
    hour_of_day       = 3
    offset_type       = "STRUCTURED"
    time_zone         = "UTC"
    retention_seconds = 47 * 3600
  }

  schedules {
    backup_type       = "INCREMENTAL"
    period            = "ONE_WEEK"
    day_of_week       = "WEDNESDAY"
    hour_of_day       = 15
    offset_type       = "STRUCTURED"
    time_zone         = "UTC"
    retention_seconds = 13 * 24 * 3600
  }
}

resource "oci_core_volume_backup_policy_assignment" "boot" {
  asset_id  = oci_core_instance.fznx_01.boot_volume_id
  policy_id = oci_core_volume_backup_policy.boot.id
}

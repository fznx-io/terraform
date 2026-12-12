# Budget for the whole tenancy: everything here should be Always Free, so any
# charge at all is a mistake. Created through the SDK on 2026-12-12 and
# imported (see README). OCI adds Oracle-Tags (CreatedBy/CreatedOn) defined
# tags by itself, so those are ignored to keep the plan clean.
resource "oci_budget_budget" "monthly" {
  compartment_id = var.tenancy_ocid
  display_name   = "monthly-1usd"
  description    = "Alert on any spend: account should stay within Always Free"
  amount         = var.budget_amount
  reset_period   = "MONTHLY"
  target_type    = "COMPARTMENT"
  targets        = [var.tenancy_ocid]

  lifecycle {
    ignore_changes = [defined_tags]
  }
}

locals {
  budget_alert_rules = {
    "any-spend" = {
      type           = "ACTUAL"
      threshold      = 0.01
      threshold_type = "ABSOLUTE"
      message        = "Oracle Cloud: spend detected (> $0.01) - Always Free exceeded?"
    }
    "actual-1usd" = {
      type           = "ACTUAL"
      threshold      = 100
      threshold_type = "PERCENTAGE"
      message        = "Oracle Cloud: actual spend reached $1 this month"
    }
    "forecast-1usd" = {
      type           = "FORECAST"
      threshold      = 100
      threshold_type = "PERCENTAGE"
      message        = "Oracle Cloud: forecast spend above $1 this month"
    }
  }
}

resource "oci_budget_alert_rule" "monthly" {
  for_each = local.budget_alert_rules

  budget_id      = oci_budget_budget.monthly.id
  display_name   = each.key
  type           = each.value.type
  threshold      = each.value.threshold
  threshold_type = each.value.threshold_type
  message        = each.value.message
  recipients     = var.budget_alert_email

  lifecycle {
    ignore_changes = [defined_tags]
  }
}

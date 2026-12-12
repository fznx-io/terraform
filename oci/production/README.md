# OCI production (fznx-01)

Oracle Cloud Always Free host for fznx.io in `ap-batam-1`: one Ampere A1
(arm64) instance, 2 OCPU / 12 GB, 200 GB boot volume, Ubuntu 24.04: the
whole Always Free A1 and block storage allowance on one VM.

## Resources
- Compartment `fznx-production` under the tenancy root
- VCN `10.2.0.0/16` (`fznx`), internet gateway, route table, public subnet `10.2.1.0/24`
- Security list: 22/tcp from `ssh_source`, 80/443 only from Cloudflare, ICMP 3/4, all egress
- Instance `fznx-01` (`VM.Standard.A1.Flex`), cloud-init: user `fauzan`, Docker + compose, nginx, iptables 80/443, Asia/Jakarta, unattended-upgrades
- Reserved public IP `fznx-01-ip` (survives instance recreation)
- Budget `monthly-1usd` on the whole tenancy ($1/month) with alert rules
  `any-spend` (actual > $0.01), `actual-1usd` (actual 100%) and
  `forecast-1usd` (forecast 100%), emailing `budget_alert_email`
- Quota `always-free-only` on the tenancy: every compute shape zeroed except A1
  (2 OCPU / 12 GB) and block storage capped at 200 GB, so nothing beyond
  Always Free can be created. Budgets only alert; the quota is the hard limit.
  Raise it in `quotas.tf` before resizing or adding volumes.
- Boot volume backups (`backup.tf`): incremental, daily at 03:00 UTC kept 47 h
  and weekly on Wednesday 15:00 UTC kept 13 days, so at most 2 + 2 exist. The
  quota caps backups at 5 (the free allowance), which leaves one slot for a
  manual backup. Restore by replacing fznx-01's boot volume from a backup
  (Instance → Boot volume → Replace) rather than launching a new instance,
  which needs scarce A1 capacity.

## Setup
- Auth: `~/.oci/config` profile `DEFAULT` (`oci_config_profile` to change).
- `cp secrets.auto.tfvars.example secrets.auto.tfvars` and fill in the
  tenancy OCID, SSH public keys and budget alert email. It is gitignored;
  never commit it.
- State is local (`terraform.tfstate`, gitignored), like `cloudflare/`.
  Back it up.

## Usage
```bash
terraform init
terraform plan
terraform apply            # or ./apply-retry.sh when A1 capacity is short
```

`apply-retry.sh [max_seconds]` re-runs `terraform apply -auto-approve` while
OCI returns "Out of host capacity" (60-120 s backoff, default max 6 h). It
applies without a prompt, so review `terraform plan` first.

## Budget import
The budget was created through the SDK before it was in Terraform, so a fresh
state needs it imported (OCIDs from the console or `oci budgets budget list`):
```bash
terraform import oci_budget_budget.monthly <budget_ocid>
terraform import 'oci_budget_alert_rule.monthly["any-spend"]' budgets/<budget_ocid>/alertRules/<rule_ocid>
# same for "actual-1usd" and "forecast-1usd"
```

## Notes
- Image and cloud-init are first-boot only (`ignore_changes`); rebuild with
  `terraform apply -replace=oci_core_instance.fznx_01`.
- Always Free (Oracle docs, checked 2026-12-12): A1 1,500 OCPU-hours +
  9,000 GB-hours a month (2 OCPU / 12 GB) and 200 GB of boot + block volume
  storage in total. fznx-01 uses all of it, so any extra instance, block
  volume or bigger shape is billed (and refused by the quota). `variables.tf` validates the limits; the
  boot volume is pinned to Balanced (10 VPUs/GB), since higher performance
  units bill even inside the free 200 GB.
- Docker publishes ports through its own iptables chains, so 3000/8000 are
  closed by the security list, not by the host's INPUT rules.

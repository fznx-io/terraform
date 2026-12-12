# OCI production (fznx-01)

Oracle Cloud Always Free host for fznx.io in `ap-batam-1`: one Ampere A1
(arm64) instance, 2 OCPU / 12 GB, 50 GB boot volume, Ubuntu 24.04.

## Resources
- Compartment `fznx-production` under the tenancy root
- VCN `10.2.0.0/16` (`fznx`), internet gateway, route table, public subnet `10.2.1.0/24`
- Security list: 22/tcp from `ssh_source`, 80/443 only from Cloudflare, ICMP 3/4, all egress
- Instance `fznx-01` (`VM.Standard.A1.Flex`), cloud-init: user `fauzan`, Docker + compose, nginx, iptables 80/443, Asia/Jakarta, unattended-upgrades
- Reserved public IP `fznx-01-ip` (survives instance recreation)

## Setup
- Auth: `~/.oci/config` profile `DEFAULT` (`oci_config_profile` to change).
- `cp secrets.auto.tfvars.example secrets.auto.tfvars` and fill in the
  tenancy OCID and SSH public keys. It is gitignored; never commit it.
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

## Notes
- Image and cloud-init are first-boot only (`ignore_changes`); rebuild with
  `terraform apply -replace=oci_core_instance.fznx_01`.
- Keep A1 at or under 2 OCPU / 12 GB and block storage under 200 GB to stay
  in Always Free (validated in `variables.tf`).
- Docker publishes ports through its own iptables chains, so 3000/8000 are
  closed by the security list, not by the host's INPUT rules.

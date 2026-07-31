# Terraform — resolve-lusine

Provisions a single EC2 instance in `eu-north-1` that runs the app as a Docker
Compose stack. State is stored **locally** (`terraform.tfstate`, gitignored).

## Layout

| File | Purpose |
|------|---------|
| `versions.tf` | Terraform & provider version pins, backend choice |
| `provider.tf` | AWS provider + default tags |
| `variables.tf` | Input variables |
| `main.tf` | Security group, (optional) key pair, EC2 instance |
| `user_data.sh` | Installs Docker and boots `docker compose up` on first launch |
| `outputs.tf` | Instance ID, public IP/DNS, app URL |
| `terraform.tfvars.example` | Copy to `terraform.tfvars` and fill in |

## Prerequisites

1. **AWS CLI + credentials** (not installed on this machine yet):
   ```bash
   sudo apt-get install -y awscli   # or the official installer
   aws configure                    # key, secret, region=eu-north-1
   ```
2. **Terraform >= 1.5**.

## First-time setup

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars   # then edit values
terraform init
```

## Importing the existing instance (i-0263ccb291f6ce373)

Your instance already exists, so we adopt it into Terraform state rather than
creating a new one.

1. **Inspect the real instance** so the config matches it (avoids destructive
   diffs):
   ```bash
   aws ec2 describe-instances --instance-ids i-0263ccb291f6ce373 \
     --region eu-north-1 \
     --query 'Reservations[].Instances[].{AMI:ImageId,Type:InstanceType,Key:KeyName,SGs:SecurityGroups,Subnet:SubnetId}'
   ```
2. Put the real `AMI`, `InstanceType`, and `KeyName` into `terraform.tfvars`.
3. **Import the instance** into state:
   ```bash
   terraform import aws_instance.app i-0263ccb291f6ce373
   ```
   If you also want Terraform to own the existing security group, import it too:
   ```bash
   terraform import aws_security_group.app sg-XXXXXXXXXXXX
   ```
4. **Reconcile** — run a plan and adjust config until the diff is empty (or only
   shows tag/attribute changes you intend):
   ```bash
   terraform plan
   ```
   The `aws_instance.app` block has `ignore_changes = [ami, user_data]` to keep
   the import from proposing a replacement. Tighten or remove those once the
   config matches reality.

## Creating fresh infrastructure instead

If you'd rather let Terraform build a new instance from scratch, skip the import
steps and just:
```bash
terraform apply
```
(Set `manage_key_pair = true` and a `public_key_path` first if you need SSH.)

## Notes / TODO

- `user_data.sh` clones from a placeholder repo URL — set `REPO_URL` to your
  real Git remote, or switch to a CI-driven deploy.
- Ingress currently defaults to `0.0.0.0/0`. Restrict `ssh_ingress_cidrs`
  (and possibly `app_ingress_cidrs`) to your own IP in `terraform.tfvars`.
- The compose stack runs Postgres on the same instance. For anything beyond
  experimentation, consider RDS instead.

# Resolve the latest Ubuntu 22.04 LTS AMI, used only when var.ami_id is empty.
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

locals {
  ami_id = var.ami_id != "" ? var.ami_id : data.aws_ami.ubuntu.id
}

# Optional: register a key pair from a local public key.
# Disabled by default (manage_key_pair = false) so importing an instance
# with a pre-existing key pair does not try to recreate it.
resource "aws_key_pair" "this" {
  count      = var.manage_key_pair ? 1 : 0
  key_name   = var.key_name
  public_key = file(var.public_key_path)
}

# The imported instance already has a security group (sg-0094635b8f042eab7,
# "launch-wizard-1") that restricts SSH and the app port to specific IPs.
# We reference it by ID rather than creating a new one, so adopting the
# instance does not change its networking. To manage the firewall rules in
# code later, import that SG into an aws_security_group resource and codify
# its rules — see README.md.
resource "aws_instance" "app" {
  ami                    = local.ami_id
  instance_type          = var.instance_type
  key_name               = var.key_name
  vpc_security_group_ids = var.security_group_ids

  # Installs Docker + Compose and boots the app stack on first launch.
  # NOTE: user_data only runs at initial launch. On an imported, already
  # running instance Terraform records this value but does not re-run it;
  # it is ignored below so it never forces a replacement.
  user_data = file("${path.module}/user_data.sh")

  root_block_device {
    volume_size = var.root_volume_size
    volume_type = "gp3"
  }

  tags = {
    Name = var.name
  }

  lifecycle {
    # Avoid destructive diffs on the imported instance. `ami` and `user_data`
    # differ from the hand-created original; changing them would replace the
    # instance. Remove entries here once config matches reality.
    ignore_changes = [ami, user_data]
  }
}

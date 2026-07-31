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

resource "aws_security_group" "app" {
  name        = "${var.name}-sg"
  description = "Allow SSH and the app port for ${var.name}"

  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = var.ssh_ingress_cidrs
  }

  ingress {
    description = "App (${var.app_port})"
    from_port   = var.app_port
    to_port     = var.app_port
    protocol    = "tcp"
    cidr_blocks = var.app_ingress_cidrs
  }

  egress {
    description = "All outbound"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.name}-sg"
  }
}

resource "aws_instance" "app" {
  ami                    = local.ami_id
  instance_type          = var.instance_type
  key_name               = var.key_name
  vpc_security_group_ids = [aws_security_group.app.id]

  # Installs Docker + Compose and boots the app stack on first launch.
  # NOTE: user_data only runs at initial launch. When importing an already
  # running instance, Terraform records this value but does not re-run it;
  # changing it later would force replacement, so it is ignored below.
  user_data = file("${path.module}/user_data.sh")

  root_block_device {
    volume_size = 20
    volume_type = "gp3"
  }

  tags = {
    Name = var.name
  }

  lifecycle {
    # Avoid destructive diffs on an imported instance whose AMI/user_data
    # differ from this config. Remove entries once config matches reality.
    ignore_changes = [ami, user_data]
  }
}

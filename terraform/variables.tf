variable "region" {
  description = "AWS region the instance lives in."
  type        = string
  default     = "eu-north-1"
}

variable "name" {
  description = "Name prefix applied to created resources."
  type        = string
  default     = "resolve-lusine"
}

variable "instance_type" {
  description = "EC2 instance type. Must match the real instance when importing."
  type        = string
  default     = "t3.micro"
}

variable "ami_id" {
  description = <<-EOT
    AMI the instance boots from. When importing, set this to the AMI the
    existing instance actually uses (see the import notes in README.md).
    Leave empty to use the latest Ubuntu 22.04 LTS AMI resolved by the
    data source in main.tf.
  EOT
  type        = string
  default     = ""
}

variable "key_name" {
  description = "Name of the EC2 key pair used for SSH. Must match the existing instance when importing."
  type        = string
  default     = "resolve-lusine-key"
}

variable "public_key_path" {
  description = <<-EOT
    Path to a local SSH public key to register as the key pair. Only used
    when creating a new key pair. When importing an instance that already
    has a key pair, set manage_key_pair = false and leave this as-is.
  EOT
  type        = string
  default     = "~/.ssh/id_rsa.pub"
}

variable "manage_key_pair" {
  description = "Whether Terraform should create/manage the aws_key_pair resource."
  type        = bool
  default     = false
}

variable "app_port" {
  description = "Port the app is published on (matches APP_PORT in docker-compose)."
  type        = number
  default     = 3000
}

variable "security_group_ids" {
  description = <<-EOT
    Security groups attached to the instance. Defaults to the existing
    launch-wizard-1 group the instance was created with, so importing does
    not change its networking.
  EOT
  type        = list(string)
  default     = ["sg-0094635b8f042eab7"]
}

variable "root_volume_size" {
  description = "Root EBS volume size in GiB. Matches the existing instance (16)."
  type        = number
  default     = 16
}

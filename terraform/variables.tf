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

variable "ssh_ingress_cidrs" {
  description = "CIDR blocks allowed to reach SSH (port 22). Restrict this to your IP."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "app_ingress_cidrs" {
  description = "CIDR blocks allowed to reach the app port."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

output "instance_id" {
  description = "EC2 instance ID."
  value       = aws_instance.app.id
}

output "public_ip" {
  description = "Public IP of the instance."
  value       = aws_instance.app.public_ip
}

output "public_dns" {
  description = "Public DNS name of the instance."
  value       = aws_instance.app.public_dns
}

output "app_url" {
  description = "URL the app is reachable at."
  value       = "http://${aws_instance.app.public_ip}:${var.app_port}"
}

output "security_group_ids" {
  description = "Security groups attached to the instance."
  value       = aws_instance.app.vpc_security_group_ids
}

output "alb_dns" {
  description = "ALB DNS Name"
  value       = aws_lb.alb.dns_name
}

output "ec2_app1_public_ip" {
  value = aws_instance.app1.public_ip
}

output "ec2_app2_public_ip" {
  value = aws_instance.app2.public_ip
}

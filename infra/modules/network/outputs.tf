output "vpc_id" {
  description = "The ID of the created VPC."
  value       = aws_vpc.main.id
}

output "public_subnet_ids" {
  description = "IDs of the public subnets."
  value       = aws_subnet.public[*].id
}

output "private_app_subnet_ids" {
  description = "IDs of the private frontend application subnets."
  value       = aws_subnet.private_app[*].id
}

output "private_backend_subnet_ids" {
  description = "IDs of the private backend application subnets."
  value       = aws_subnet.private_backend[*].id
}

output "private_data_subnet_ids" {
  description = "IDs of the private data subnets."
  value       = aws_subnet.private_data[*].id
}

output "private_app_route_table_id" {
  description = "Route table associated with private frontend application subnets."
  value       = aws_route_table.private_frontend.id
}

output "private_backend_route_table_id" {
  description = "Route table associated with private backend application subnets."
  value       = aws_route_table.private_backend.id
}

output "s3_gateway_endpoint_id" {
  description = "S3 gateway endpoint used by private application subnets."
  value       = aws_vpc_endpoint.s3.id
}

output "alb_dns_name" {
  description = "DNS name of the application load balancer."
  value       = aws_lb.main.dns_name
}

output "alb_security_group_id" {
  description = "Security group ID used by the public application load balancer."
  value       = aws_security_group.alb.id
}

output "frontend_target_group_arn" {
  description = "ARN of the ALB target group for the static frontend."
  value       = aws_lb_target_group.frontend.arn
}

output "backend_target_group_arn" {
  description = "ARN of the ALB target group for the Vikunja API."
  value       = aws_lb_target_group.backend.arn
}

output "internal_alb_dns_name" {
  description = "DNS name of the private frontend-to-backend API load balancer."
  value       = aws_lb.internal.dns_name
}

output "internal_alb_security_group_id" {
  description = "Security group ID of the private API load balancer."
  value       = aws_security_group.internal_alb.id
}

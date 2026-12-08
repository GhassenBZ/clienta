output "vpc_id" {
  description = "The ID of the created VPC."
  value       = aws_vpc.main.id
}

output "public_subnet_ids" {
  description = "IDs of the public subnets."
  value       = aws_subnet.public[*].id
}

output "private_app_subnet_ids" {
  description = "IDs of the private frontend subnets."
  value       = aws_subnet.private_app[*].id
}

output "private_backend_subnet_ids" {
  description = "IDs of the private backend subnets."
  value       = aws_subnet.private_backend[*].id
}

output "private_data_subnet_ids" {
  description = "IDs of the private data subnets."
  value       = aws_subnet.private_data[*].id
}

output "public_subnet_cidrs" {
  description = "CIDR ranges reserved for internet-facing ALB nodes."
  value       = aws_subnet.public[*].cidr_block
}

output "private_app_subnet_cidrs" {
  description = "CIDR ranges reserved for frontend and internal ALB nodes."
  value       = aws_subnet.private_app[*].cidr_block
}

output "private_backend_subnet_cidrs" {
  description = "CIDR ranges reserved for Vikunja API instances."
  value       = aws_subnet.private_backend[*].cidr_block
}

output "private_data_subnet_cidrs" {
  description = "CIDR ranges reserved for the private database tier."
  value       = aws_subnet.private_data[*].cidr_block
}

output "private_app_route_table_id" {
  description = "Route table associated with private application subnets."
  value       = aws_route_table.private_app.id
}

output "s3_gateway_endpoint_id" {
  description = "S3 gateway endpoint used by private application subnets."
  value       = aws_vpc_endpoint.s3.id
}

output "s3_prefix_list_id" {
  description = "Regional S3 prefix list used to restrict application-tier egress."
  value       = data.aws_prefix_list.s3.id
}

output "cloudwatch_logs_endpoint_id" {
  description = "Private interface endpoint used to deliver instance logs to CloudWatch."
  value       = aws_vpc_endpoint.cloudwatch_logs.id
}

output "alb_dns_name" {
  description = "DNS name of the application load balancer."
  value       = aws_lb.main.dns_name
}

output "alb_arn" {
  description = "ARN of the public application load balancer."
  value       = aws_lb.main.arn
}

output "alb_arn_suffix" {
  description = "CloudWatch metric dimension for the public ALB."
  value       = aws_lb.main.arn_suffix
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

output "internal_alb_arn_suffix" {
  description = "CloudWatch metric dimension for the private API ALB."
  value       = aws_lb.internal.arn_suffix
}

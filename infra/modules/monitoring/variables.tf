variable "public_alb_arn_suffix" {
  description = "CloudWatch LoadBalancer dimension for the public ALB."
  type        = string
}

variable "internal_alb_arn_suffix" {
  description = "CloudWatch LoadBalancer dimension for the internal API ALB."
  type        = string
}
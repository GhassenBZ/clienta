variable "vpc_id" {
  description = "The VPC ID to attach security groups to."
  type        = string
}

variable "public_subnet_cidrs" {
  description = "Public subnet CIDRs containing only internet-facing ALB nodes."
  type        = list(string)
}

variable "private_app_subnet_cidrs" {
  description = "Private frontend subnet CIDRs containing frontend and internal ALB nodes."
  type        = list(string)
}

variable "private_backend_subnet_cidrs" {
  description = "Private backend subnet CIDRs containing Vikunja API instances."
  type        = list(string)
}

variable "private_data_subnet_cidrs" {
  description = "Private data subnet CIDRs containing the RDS instance."
  type        = list(string)
}

variable "s3_prefix_list_id" {
  description = "Regional S3 prefix list used to restrict application-tier egress."
  type        = string
}

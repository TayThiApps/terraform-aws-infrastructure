variable "vpc_id" {
  description = "ID of the VPC where security groups will be created."
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block of the VPC (for intra-VPC rules)."
  type        = string
}

variable "peer_vpc_cidr" {
  description = "CIDR block of the peer VPC (for cross-VPC rules)."
  type        = string
}

variable "name_prefix" {
  description = "Prefix for security group names."
  type        = string
}

variable "tags" {
  description = "Common tags to apply to security groups."
  type        = map(string)
  default     = {}
}

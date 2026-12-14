variable "role_name" {
  description = "Name of the IAM role."
  type        = string
}

variable "tags" {
  description = "Common tags to apply to IAM resources."
  type        = map(string)
  default     = {}
}

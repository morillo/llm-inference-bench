variable "project" {
  type    = string
  default = "llm-inference-bench"
}

variable "region" {
  type    = string
  default = "us-east-1"
}

variable "az" {
  type        = string
  description = "Availability zone with the cheapest spot price (Phase 1.3)"
}

variable "my_ip" {
  type        = string
  description = "Your public IP as a /32 CIDR; the only source allowed to SSH"
}

variable "instance_type" {
  type    = string
  default = "g6.2xlarge"
}

variable "use_spot" {
  type    = bool
  default = true
}

variable "root_gb" {
  type    = number
  default = 120
}

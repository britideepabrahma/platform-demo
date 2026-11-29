variable "name" { type = string }
variable "kubernetes_version" { type = string }
variable "subnet_ids" { type = list(string) }
variable "instance_types" {
  type    = list(string)
  default = ["t3.medium"]
}
variable "min_size" {
  type    = number
  default = 1
}
variable "desired_size" {
  type    = number
  default = 2
}
variable "max_size" {
  type    = number
  default = 3
}
variable "endpoint_public_access" {
  type        = bool
  default     = false
  description = "Expose the Kubernetes API publicly. Keep false in prod; access via VPN/bastion."
}

variable "public_access_cidrs" {
  type        = list(string)
  default     = []
  description = "Allowed CIDRs if public access is enabled (e.g. office/VPN IPs). Never 0.0.0.0/0."
}
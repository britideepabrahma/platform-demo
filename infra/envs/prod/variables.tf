variable "region" {
  type    = string
  default = "eu-central-1" # Frankfurt
}

variable "kubernetes_version" {
  type    = string
  default = "1.34" # check the currently supported EKS versions before a real deploy
}
provider "aws" {
  region = var.region
  default_tags {
    tags = {
      Project   = "platform-demo"
      ManagedBy = "terraform"
      Env       = "prod"
    }
  }
}

locals {
  name = "platform-demo"
  azs  = ["${var.region}a", "${var.region}b"]
}

module "network" {
  source = "../../modules/network"
  name   = local.name
  cidr   = "10.0.0.0/16"
  azs    = local.azs
}

module "eks" {
  source             = "../../modules/eks"
  name               = local.name
  kubernetes_version = var.kubernetes_version
  subnet_ids         = module.network.private_subnet_ids
}

output "cluster_name" { value = module.eks.cluster_name }
output "cluster_endpoint" { value = module.eks.cluster_endpoint }
terraform {
  backend "s3" {
    bucket       = "platform-demo-tfstate" # would be created once, separately
    key          = "prod/terraform.tfstate"
    region       = "eu-central-1"
    encrypt      = true
    use_lockfile = true # S3-native state locking
  }
}
terraform {
  backend "s3" {
    bucket       = "terraform-states-arash"
    key          = "multi-env/terraform.tfstate"
    region       = "eu-central-1"
    use_lockfile = true
    encrypt      = true
  }
}
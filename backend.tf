terraform {
  backend "s3" {
    bucket       = "terraform-states-arash-484908302618-eu-central-1-an"
    key          = "multi-env/terraform.tfstate"
    region       = "eu-central-1"
    use_lockfile = true
    encrypt      = true
  }
}
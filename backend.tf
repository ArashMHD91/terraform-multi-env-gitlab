terraform {
  backend "s3" {
    bucket         = "terraform-states-arash"   # your bucket name
    key            = "multi-env/terraform.tfstate"
    region         = "eu-central-1"
    dynamodb_table = "terraform-state-lock"
    encrypt        = true
  }
}
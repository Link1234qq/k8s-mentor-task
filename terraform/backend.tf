terraform {
  backend "s3" {
    bucket       = "mentoring-state-bucket"
    key          = "k8s-mentor-task/dev/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}

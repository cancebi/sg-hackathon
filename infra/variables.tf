variable "aws_region" {
  type    = string
  default = "eu-north-1"
}

variable "project_name" {
  type    = string
  default = "sg-hackathon"
}

variable "environment" {
  type    = string
  default = "dev"
}

variable "github_oidc_subject" {
  type        = string
  description = "Authorized GitHub Actions OIDC subject"
}
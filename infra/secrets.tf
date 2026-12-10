resource "aws_secretsmanager_secret" "dockerhub" {
  name        = "${var.project_name}/dockerhub"
  description = "Private Docker Hub registry credentials"
}
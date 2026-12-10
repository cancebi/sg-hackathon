output "github_deploy_role_arn" {
  value = aws_iam_role.github_deploy.arn
}

output "app_url" {
  description = "Public application URL"
  value       = "http://${aws_lb.main.dns_name}"
}
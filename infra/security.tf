resource "aws_security_group" "alb" {
  name        = "alb-security-group"
  description = "Security group for the load balancer"
  vpc_id      = aws_vpc.vpc.id

  tags = {
    Name = "${var.project_name}-alb-sg"
  }
}

resource "aws_security_group" "app" {
  name        = "app-security-group"
  description = "Security group for ECS tasks"
  vpc_id      = aws_vpc.vpc.id

  tags = {
    Name = "${var.project_name}-app-sg"
  }
}

#allo incoming traffic to alb on port 80
resource "aws_vpc_security_group_ingress_rule" "alb_http" {
  security_group_id = aws_security_group.alb.id

  cidr_ipv4   = "0.0.0.0/0"
  from_port   = 80
  to_port     = 80
  ip_protocol = "tcp"
}

#allow outgoing traffic from alb to app on port 8000
resource "aws_vpc_security_group_egress_rule" "alb_to_app" {
  security_group_id            = aws_security_group.alb.id
  referenced_security_group_id = aws_security_group.app.id

  from_port   = 8000
  to_port     = 8000
  ip_protocol = "tcp"
}

#allow incoming traffic to app from alb on port 8000
resource "aws_vpc_security_group_ingress_rule" "app_from_alb" {
  security_group_id            = aws_security_group.app.id
  referenced_security_group_id = aws_security_group.alb.id

  from_port   = 8000
  to_port     = 8000
  ip_protocol = "tcp"
}

#allow app to communicate via port 443
resource "aws_vpc_security_group_egress_rule" "app_https" {
  security_group_id = aws_security_group.app.id

  cidr_ipv4   = "0.0.0.0/0"
  from_port   = 443
  to_port     = 443
  ip_protocol = "tcp"
}
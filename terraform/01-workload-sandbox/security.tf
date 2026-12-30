# Each rule is its own resource (no inline ingress/egress blocks). The fault
# injector will delete one rule out-of-band, and the next `terraform apply`
# recreates exactly that rule.

resource "aws_security_group" "alb" {
  name        = "${var.name}-alb-sg"
  description = "Public HTTP to the load balancer"
  vpc_id      = aws_vpc.this.id

  tags = { Name = "${var.name}-alb-sg" }
}

resource "aws_vpc_security_group_ingress_rule" "alb_http" {
  for_each = var.allowed_http_cidrs

  security_group_id = aws_security_group.alb.id
  description       = "HTTP from allowed clients"
  cidr_ipv4         = each.value
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
}

resource "aws_vpc_security_group_egress_rule" "alb_all" {
  security_group_id = aws_security_group.alb.id
  description       = "All outbound"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

resource "aws_security_group" "ec2" {
  name        = "${var.name}-ec2-sg"
  description = "App port from the ALB only, no SSH"
  vpc_id      = aws_vpc.this.id

  tags = { Name = "${var.name}-ec2-sg" }
}

# The source is the ALB's security group, not a CIDR. The instance has a public
# IP, but nobody can reach port 8080 without going through the ALB.
resource "aws_vpc_security_group_ingress_rule" "ec2_from_alb" {
  security_group_id            = aws_security_group.ec2.id
  description                  = "App traffic and health checks from the ALB"
  referenced_security_group_id = aws_security_group.alb.id
  ip_protocol                  = "tcp"
  from_port                    = var.app_port
  to_port                      = var.app_port
}

# HTTPS covers SSM, CloudWatch Logs and the Amazon Linux package repos.
resource "aws_vpc_security_group_egress_rule" "ec2_https" {
  security_group_id = aws_security_group.ec2.id
  description       = "HTTPS to AWS APIs and package repos"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

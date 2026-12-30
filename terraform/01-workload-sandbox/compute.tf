resource "aws_cloudwatch_log_group" "app" {
  name              = "/aws/ec2/${var.name}"
  retention_in_days = var.log_retention_days
}

data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

resource "aws_instance" "web" {
  ami                         = data.aws_ssm_parameter.al2023.insecure_value
  instance_type               = var.instance_type
  subnet_id                   = aws_subnet.public[sort(keys(var.public_subnets))[0]].id
  vpc_security_group_ids      = [aws_security_group.ec2.id]
  iam_instance_profile        = aws_iam_instance_profile.instance.name
  associate_public_ip_address = true # outbound path, because there is no NAT Gateway

  user_data = templatefile("${path.module}/files/user_data.sh.tftpl", {
    app_port  = var.app_port
    log_group = aws_cloudwatch_log_group.app.name
    webapp_py = file("${path.module}/files/webapp.py")
  })
  user_data_replace_on_change = true

  # IMDSv2 only, so an SSRF bug in the app can't easily steal role credentials.
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  # T3 defaults to "unlimited", which can bill for sustained CPU bursts.
  credit_specification {
    cpu_credits = "standard"
  }

  root_block_device {
    volume_type = "gp3"
    encrypted   = true
  }

  tags = { Name = "${var.name}-web" }

  lifecycle {
    # AWS publishes new AMIs often. Don't replace the instance mid-lab for that.
    ignore_changes = [ami]
  }

  # First boot installs a package, so networking must be ready before launch.
  depends_on = [
    aws_route_table_association.public,
    aws_vpc_security_group_egress_rule.ec2_https,
    aws_iam_role_policy.write_app_logs,
    aws_iam_role_policy_attachment.ssm,
  ]
}

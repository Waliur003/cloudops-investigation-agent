# The agent and the fault injector will read these with `terraform output -json`.

output "region" {
  value = var.region
}

output "alb_url" {
  value = "http://${aws_lb.this.dns_name}"
}

output "alb_name" {
  value = aws_lb.this.name
}

output "target_group_name" {
  value = aws_lb_target_group.app.name
}

output "target_group_arn" {
  value = aws_lb_target_group.app.arn
}

output "instance_id" {
  value = aws_instance.web.id
}

output "alb_security_group_id" {
  value = aws_security_group.alb.id
}

output "ec2_security_group_id" {
  value = aws_security_group.ec2.id
}

output "app_port" {
  value = var.app_port
}

output "log_group_name" {
  value = aws_cloudwatch_log_group.app.name
}

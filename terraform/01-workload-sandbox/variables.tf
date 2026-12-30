variable "region" {
  description = "AWS region for the sandbox."
  type        = string
  default     = "us-east-1"
}

variable "name" {
  description = "Prefix for every resource name."
  type        = string
  default     = "incident-lab"
}

variable "vpc_cidr" {
  description = "VPC address range."
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnets" {
  description = "Availability Zone => CIDR. An ALB needs subnets in at least two AZs."
  type        = map(string)
  default = {
    "us-east-1a" = "10.0.1.0/24"
    "us-east-1b" = "10.0.2.0/24"
  }

  validation {
    condition     = length(var.public_subnets) >= 2
    error_message = "An Application Load Balancer needs subnets in at least two Availability Zones."
  }
}

variable "allowed_http_cidrs" {
  description = "Who can reach the ALB on port 80. Set to [\"YOUR.IP/32\"] to keep internet scanners out of your logs."
  type        = set(string)
  default     = ["0.0.0.0/0"]
}

variable "instance_type" {
  description = "EC2 instance type (x86_64)."
  type        = string
  default     = "t3.micro"
}

variable "app_port" {
  description = "Port the web app listens on."
  type        = number
  default     = 8080
}

variable "log_retention_days" {
  description = "CloudWatch Logs retention."
  type        = number
  default     = 7
}

# PHASE 1 - AWS provider and production VPC inputs
variable "aws_region" {
  description = "AWS region where resources will be deployed"
  type        = string
}

variable "project_name" {
  description = "Name of the project"
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block for the production VPC"
  type        = string
}

# PHASE 2 - Subnet inputs
# Defaults are compatible with the existing 10.10.0.0/16 VPC.
# For a different VPC CIDR, update these ranges before planning.
variable "public_subnet_cidrs" {
  description = "Two non-overlapping public subnet CIDRs, one per Availability Zone"
  type        = list(string)
  default     = ["10.10.1.0/24", "10.10.2.0/24"]

  validation {
    condition     = length(var.public_subnet_cidrs) == 2
    error_message = "Provide exactly two public subnet CIDR blocks."
  }
}

variable "private_subnet_cidrs" {
  description = "Two non-overlapping private subnet CIDRs, one per Availability Zone"
  type        = list(string)
  default     = ["10.10.11.0/24", "10.10.12.0/24"]

  validation {
    condition     = length(var.private_subnet_cidrs) == 2
    error_message = "Provide exactly two private subnet CIDR blocks."
  }
}


# ============================================================
# PHASE 3 - Public internet routing
# Registry: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route_table
# Default IPv4 route destination.
# ============================================================
variable "internet_route_cidr" {
  description = "Default destination for internet-bound IPv4 traffic"
  type        = string
  default     = "0.0.0.0/0"
}

# ============================================================
# PHASE 4 - NAT and private outbound routing
# Registry: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/nat_gateway
# NAT configuration inputs reserved for the resilience phase.
# ============================================================
variable "enable_nat_gateway" {
  description = "Whether private subnet outbound internet access uses NAT"
  type        = bool
  default     = true
}

variable "nat_gateway_per_az" {
  description = "Deploy one NAT Gateway per AZ for resilience when implemented"
  type        = bool
  default     = false
}

# ============================================================
# PHASE 5 - Security groups and application traffic
# Registry: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group
# Web, application and database service ports.
# ============================================================
variable "web_port" {
  description = "HTTP listening port for the web tier"
  type        = number
  default     = 80
}

variable "app_port" {
  description = "Listening port for the private application tier"
  type        = number
  default     = 8080
}

variable "database_port" {
  description = "Port the application can use to reach PostgreSQL"
  type        = number
  default     = 5432
}

# ============================================================
# PHASE 6 - Network ACL design
# Registry: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/network_acl
# The current baseline ACLs allow all traffic. Apply stricter
# CIDRs only together with the required return/ephemeral ports.
# ============================================================
variable "approved_management_cidrs" {
  description = "Authorized administrator IPv4 CIDRs for future restricted access"
  type        = list(string)
  default     = []
}

# ============================================================
# PHASE 7 - EC2 launch templates and instances
# Registry: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/launch_template
# The Phase 7 launch templates already reference this input.
# ============================================================
variable "ec2_instance_type" {
  description = "Instance size for web and application servers"
  type        = string
  default     = "t3.micro"
}

# PHASE 8 - Application Load Balancer (DISABLED)
# variable "alb_listener_port" {
#   description = "Public HTTP listener port"
#   type        = number
#   default     = 80
# }
# variable "alb_health_check_path" {
#   description = "Web target health check path"
#   type        = string
#   default     = "/"
# }
#
# PHASE 9 - Auto Scaling (DISABLED)
# variable "web_min_size" {
#   type    = number
#   default = 1
# }
# variable "web_max_size" {
#   type    = number
#   default = 4
# }
# variable "web_desired_capacity" {
#   type    = number
#   default = 2
# }
#
# PHASE 10 - Isolated database subnets and RDS (DISABLED)
# variable "database_subnet_cidrs" {
#   description = "Two isolated database subnet CIDRs"
#   type        = list(string)
#   default     = ["10.10.21.0/24", "10.10.22.0/24"]
#   validation {
#     condition     = length(var.database_subnet_cidrs) == 2
#     error_message = "Provide exactly two database subnet CIDRs."
#   }
# }
# variable "db_instance_class" {
#   type    = string
#   default = "db.t3.micro"
# }
# variable "db_multi_az" {
#   type    = bool
#   default = false
# }
#
# PHASE 11 - Monitoring and cost alerts (DISABLED)
# variable "vpc_flow_log_retention_days" {
#   type    = number
#   default = 7
# }
# variable "monthly_budget_usd" {
#   type    = number
#   default = 50
# }
# variable "alert_email" {
#   description = "Email address for operational and budget alerts"
#   type        = string
# }
#
# PHASE 13 - Transit Gateway and multi-VPC connectivity (DISABLED)
# variable "development_vpc_cidr" {
#   type    = string
#   default = "10.20.0.0/16"
# }
# variable "shared_services_vpc_cidr" {
#   type    = string
#   default = "10.30.0.0/16"
# }
#

# ============================================================
# PHASE 1 - Existing production VPC (preserved)
# ============================================================
resource "aws_vpc" "production" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "${var.project_name}-production-vpc"
  }
}

# ============================================================
# PHASE 2 - Public and private subnet segmentation
# Registry: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/subnet
# ============================================================

# Discover two currently available Availability Zones in the AWS region.
# The AWS account determines which zone names are returned.
data "aws_availability_zones" "available" {
  state = "available"
}

# Create one public-designated subnet in each of the first two AZs.
# map_public_ip_on_launch does NOT make a subnet publicly routed.
# An Internet Gateway and appropriate route table are added later.
resource "aws_subnet" "public" {
  count                   = length(var.public_subnet_cidrs)
  vpc_id                  = aws_vpc.production.id
  cidr_block              = var.public_subnet_cidrs[count.index]
  availability_zone       = data.aws_availability_zones.available.names[count.index]
  map_public_ip_on_launch = true

  tags = {
    Name = "${var.project_name}-public-subnet-${count.index + 1}"
    Tier = "public"
  }
}

# Create one private subnet in each of the first two AZs.
# No automatic public IPs; private outbound routing is a later phase.
resource "aws_subnet" "private" {
  count                   = length(var.private_subnet_cidrs)
  vpc_id                  = aws_vpc.production.id
  cidr_block              = var.private_subnet_cidrs[count.index]
  availability_zone       = data.aws_availability_zones.available.names[count.index]
  map_public_ip_on_launch = false

  tags = {
    Name = "${var.project_name}-private-subnet-${count.index + 1}"
    Tier = "private"
  }
}

# ============================================================
# PHASE 3 - Internet Gateway and public routing
# Registry: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/internet_gateway
# Registry: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route_table
# Registry: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route_table_association
# ============================================================
# Connect the existing VPC to an Internet Gateway.
resource "aws_internet_gateway" "production" {
  vpc_id = aws_vpc.production.id
  tags = { Name = "${var.project_name}-igw" }
}

# Create one public route table with an Internet default route.
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.production.id
  route {
    cidr_block = var.internet_route_cidr
    gateway_id = aws_internet_gateway.production.id
  }
  tags = { Name = "${var.project_name}-public-rt" }
}

# Associate both public subnets with the public route table.
resource "aws_route_table_association" "public" {
  count          = length(aws_subnet.public)
  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

# ============================================================
# PHASE 4 - NAT Gateway and private routing
# Registry: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eip
# Registry: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/nat_gateway
# ============================================================
# Allocate one Elastic IP for the NAT Gateway; charges may apply.
resource "aws_eip" "nat" {
  domain = "vpc"
  tags   = { Name = "${var.project_name}-nat-eip" }
}

# Place the NAT Gateway in the first public subnet.
# A single NAT Gateway is lower-cost but not AZ-resilient.
resource "aws_nat_gateway" "production" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public[0].id
  depends_on    = [aws_internet_gateway.production]
  tags          = { Name = "${var.project_name}-nat" }
}

# Add private default routing via NAT, for both private subnets.
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.production.id
  route {
    cidr_block     = var.internet_route_cidr
    nat_gateway_id = aws_nat_gateway.production.id
  }
  tags = { Name = "${var.project_name}-private-rt" }
}

resource "aws_route_table_association" "private" {
  count          = length(aws_subnet.private)
  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private.id
}

# ============================================================
# PHASE 5 - Three-tier security groups
# Registry: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group
# ============================================================
# Public web tier: permit HTTP from the internet; all outbound.
resource "aws_security_group" "web" {
  name_prefix = "${var.project_name}-web-"
  description = "Public web tier HTTP ingress"
  vpc_id      = aws_vpc.production.id
  ingress {
    description = "HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    from_port = 0
    to_port = 0
    protocol = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Name = "${var.project_name}-web-sg" }
}

# Private application tier: only allow TCP 8080 from web security group.
resource "aws_security_group" "app" {
  name_prefix = "${var.project_name}-app-"
  description = "Private application tier"
  vpc_id      = aws_vpc.production.id
  ingress {
    description     = "Application traffic from web"
    from_port       = 8080
    to_port         = 8080
    protocol        = "tcp"
    security_groups = [aws_security_group.web.id]
  }
  egress {
    from_port = 0
    to_port = 0
    protocol = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Name = "${var.project_name}-app-sg" }
}

# Database boundary: allow PostgreSQL only from the application tier.
# A database instance is NOT deployed in this phase.
resource "aws_security_group" "database" {
  name_prefix = "${var.project_name}-db-"
  description = "Database boundary for future resources"
  vpc_id      = aws_vpc.production.id
  ingress {
    description     = "PostgreSQL from application tier"
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [aws_security_group.app.id]
  }
  egress {
    from_port = 0
    to_port = 0
    protocol = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Name = "${var.project_name}-database-sg" }
}

# ============================================================
# PHASE 6 - Public and private network ACLs
# Registry: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/network_acl
# ============================================================
# Subnet-level network access controls.
# Allow all subnet traffic; security groups enforce the tier boundaries.
# NACLs are stateless. Restrict these only after testing ephemeral-port flows.
resource "aws_network_acl" "public" {
  vpc_id     = aws_vpc.production.id
  subnet_ids = aws_subnet.public[*].id
  ingress {
    rule_no    = 100
    protocol   = "-1"
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }
  egress {
    rule_no    = 100
    protocol   = "-1"
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }
  tags = { Name = "${var.project_name}-public-nacl" }
}

resource "aws_network_acl" "private" {
  vpc_id     = aws_vpc.production.id
  subnet_ids = aws_subnet.private[*].id
  ingress {
    rule_no    = 100
    protocol   = "-1"
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }
  egress {
    rule_no    = 100
    protocol   = "-1"
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }
  tags = { Name = "${var.project_name}-private-nacl" }
}

# ============================================================
# PHASE 7 - EC2 launch templates and web/app instances
# Registry: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/launch_template
# Registry: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/instance
# Registry: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/ssm_parameter
# ============================================================
# Resolve a current Amazon Linux 2023 AMI via AWS public SSM parameter.
data "aws_ssm_parameter" "al2023_ami" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

# Define reusable web instance configuration.
resource "aws_launch_template" "web" {
  name_prefix   = "${var.project_name}-web-"
  image_id      = data.aws_ssm_parameter.al2023_ami.value
  instance_type = var.ec2_instance_type
  vpc_security_group_ids = [aws_security_group.web.id]
  user_data = base64encode(<<-EOF
    #!/bin/bash
    dnf install -y python3
    mkdir -p /opt/nexpay
    echo 'NexPay web tier' > /opt/nexpay/index.html
    cd /opt/nexpay
    nohup python3 -m http.server 80 --bind 0.0.0.0 >/var/log/nexpay-web.log 2>&1 &
  EOF
  )
  tag_specifications {
    resource_type = "instance"
    tags = { Tier = "web", Project = var.project_name }
  }
}

# Define reusable private application instance configuration.
resource "aws_launch_template" "app" {
  name_prefix   = "${var.project_name}-app-"
  image_id      = data.aws_ssm_parameter.al2023_ami.value
  instance_type = var.ec2_instance_type
  vpc_security_group_ids = [aws_security_group.app.id]
  user_data = base64encode(<<-EOF
    #!/bin/bash
    dnf install -y python3
    mkdir -p /opt/nexpay
    echo 'NexPay application tier' > /opt/nexpay/index.html
    cd /opt/nexpay
    nohup python3 -m http.server 8080 --bind 0.0.0.0 >/var/log/nexpay-app.log 2>&1 &
  EOF
  )
  tag_specifications {
    resource_type = "instance"
    tags = { Tier = "app", Project = var.project_name }
  }
}

# Launch one EC2 web server per public subnet.
resource "aws_instance" "web" {
  count     = length(aws_subnet.public)
  subnet_id = aws_subnet.public[count.index].id
  depends_on = [aws_route_table_association.public]
  launch_template {
    id      = aws_launch_template.web.id
    version = "$Latest"
  }
  tags = { Name = "${var.project_name}-web-${count.index + 1}" }
}

# Launch one EC2 application server per private subnet.
resource "aws_instance" "app" {
  count     = length(aws_subnet.private)
  subnet_id = aws_subnet.private[count.index].id
  depends_on = [aws_route_table_association.private]
  launch_template {
    id      = aws_launch_template.app.id
    version = "$Latest"
  }
  tags = { Name = "${var.project_name}-app-${count.index + 1}" }
}

# ============================================================
# PHASE 8 - Application Load Balancer (DISABLED)
# ============================================================
# # Accept public HTTP traffic and distribute it across healthy web instances.
# resource "aws_security_group" "alb" {
#   name_prefix = "${var.project_name}-alb-"
#   vpc_id      = aws_vpc.production.id
#   ingress {
#     from_port   = var.alb_listener_port
#     to_port     = var.alb_listener_port
#     protocol    = "tcp"
#     cidr_blocks = ["0.0.0.0/0"]
#   }
#   egress {
#     from_port   = 80
#     to_port     = 80
#     protocol    = "tcp"
#     cidr_blocks = var.public_subnet_cidrs
#   }
# }
#
# resource "aws_lb" "web" {
#   name               = "${var.project_name}-web-alb"
#   internal           = false
#   load_balancer_type = "application"
#   security_groups    = [aws_security_group.alb.id]
#   subnets            = aws_subnet.public[*].id
# }
#
# resource "aws_lb_target_group" "web" {
#   name     = "${var.project_name}-web-tg"
#   port     = 80
#   protocol = "HTTP"
#   vpc_id   = aws_vpc.production.id
#   health_check {
#     path    = var.alb_health_check_path
#     matcher = "200"
#   }
# }
#
# resource "aws_lb_listener" "web" {
#   load_balancer_arn = aws_lb.web.arn
#   port              = var.alb_listener_port
#   protocol          = "HTTP"
#   default_action {
#     type             = "forward"
#     target_group_arn = aws_lb_target_group.web.arn
#   }
# }
#
# resource "aws_lb_target_group_attachment" "web" {
#   count            = length(aws_instance.web)
#   target_group_arn = aws_lb_target_group.web.arn
#   target_id        = aws_instance.web[count.index].id
#   port             = 80
# }
# # The existing web security group permits direct HTTP; restrict it to the ALB
# # security group before exposing a production service.

# ============================================================
# PHASE 9 - EC2 Auto Scaling (DISABLED)
# ============================================================
# # Maintain additional web capacity across the two Availability Zones.
# # Existing standalone Phase 7 instances remain registered separately.
# resource "aws_autoscaling_group" "web" {
#   name                = "${var.project_name}-web-asg"
#   min_size            = var.web_min_size
#   max_size            = var.web_max_size
#   desired_capacity    = var.web_desired_capacity
#   vpc_zone_identifier = aws_subnet.public[*].id
#   target_group_arns   = [aws_lb_target_group.web.arn]
#   health_check_type   = "ELB"
#   health_check_grace_period = 180
#   launch_template {
#     id      = aws_launch_template.web.id
#     version = "$Latest"
#   }
# }
# resource "aws_autoscaling_policy" "web_cpu" {
#   name                   = "${var.project_name}-web-cpu"
#   autoscaling_group_name = aws_autoscaling_group.web.name
#   policy_type            = "TargetTrackingScaling"
#   target_tracking_configuration {
#     predefined_metric_specification {
#       predefined_metric_type = "ASGAverageCPUUtilization"
#     }
#     target_value = 60
#   }
# }

# ============================================================
# PHASE 10 - Isolated database subnets and RDS (DISABLED)
# ============================================================
# # Database subnets have local VPC routes only and no public internet route.
# resource "aws_subnet" "database" {
#   count                   = length(var.database_subnet_cidrs)
#   vpc_id                  = aws_vpc.production.id
#   cidr_block              = var.database_subnet_cidrs[count.index]
#   availability_zone       = data.aws_availability_zones.available.names[count.index]
#   map_public_ip_on_launch = false
#   tags = { Name = "${var.project_name}-database-${count.index + 1}" }
# }
# resource "aws_route_table" "database" {
#   vpc_id = aws_vpc.production.id
#   tags   = { Name = "${var.project_name}-database-rt" }
# }
# resource "aws_route_table_association" "database" {
#   count          = length(aws_subnet.database)
#   subnet_id      = aws_subnet.database[count.index].id
#   route_table_id = aws_route_table.database.id
# }
# resource "aws_db_subnet_group" "database" {
#   name       = "${var.project_name}-db-subnets"
#   subnet_ids = aws_subnet.database[*].id
# }
# # RDS stores the generated master password in Secrets Manager.
# resource "aws_db_instance" "database" {
#   identifier                  = "${var.project_name}-postgres"
#   engine                      = "postgres"
#   instance_class              = var.db_instance_class
#   allocated_storage           = 20
#   storage_encrypted           = true
#   db_name                     = "nexpay"
#   username                    = "nexpayadmin"
#   manage_master_user_password = true
#   db_subnet_group_name        = aws_db_subnet_group.database.name
#   vpc_security_group_ids      = [aws_security_group.database.id]
#   publicly_accessible         = false
#   multi_az                    = var.db_multi_az
#   backup_retention_period     = 7
#   skip_final_snapshot         = false
#   final_snapshot_identifier   = "${var.project_name}-postgres-final"
# }

# ============================================================
# PHASE 11 - VPC Flow Logs, CloudWatch and budget alerts (DISABLED)
# ============================================================
# # Record accepted and rejected network flows in CloudWatch Logs.
# resource "aws_cloudwatch_log_group" "vpc" {
#   name              = "/aws/vpc/${var.project_name}"
#   retention_in_days = var.vpc_flow_log_retention_days
# }
# resource "aws_iam_role" "flow_logs" {
#   name_prefix = "${var.project_name}-flow-"
#   assume_role_policy = jsonencode({
#     Version = "2012-10-17"
#     Statement = [{
#       Effect = "Allow"
#       Principal = { Service = "vpc-flow-logs.amazonaws.com" }
#       Action = "sts:AssumeRole"
#     }]
#   })
# }
# resource "aws_iam_role_policy" "flow_logs" {
#   role = aws_iam_role.flow_logs.id
#   policy = jsonencode({
#     Version = "2012-10-17"
#     Statement = [
#       { Effect = "Allow", Action = ["logs:CreateLogStream", "logs:PutLogEvents"], Resource = "${aws_cloudwatch_log_group.vpc.arn}:*" },
#       { Effect = "Allow", Action = ["logs:DescribeLogGroups", "logs:DescribeLogStreams"], Resource = "*" }
#     ]
#   })
# }
# resource "aws_flow_log" "production" {
#   vpc_id               = aws_vpc.production.id
#   traffic_type         = "ALL"
#   log_destination_type = "cloud-watch-logs"
#   log_destination      = aws_cloudwatch_log_group.vpc.arn
#   iam_role_arn         = aws_iam_role.flow_logs.arn
#   depends_on           = [aws_iam_role_policy.flow_logs]
# }
# resource "aws_sns_topic" "alerts" {
#   name = "${var.project_name}-alerts"
# }
# resource "aws_sns_topic_subscription" "email" {
#   topic_arn = aws_sns_topic.alerts.arn
#   protocol  = "email"
#   endpoint  = var.alert_email
# }
# # Notify operators when an ALB target is unhealthy.
# resource "aws_cloudwatch_metric_alarm" "unhealthy_web" {
#   alarm_name          = "${var.project_name}-unhealthy-web"
#   namespace           = "AWS/ApplicationELB"
#   metric_name         = "UnHealthyHostCount"
#   statistic           = "Maximum"
#   period              = 60
#   evaluation_periods  = 2
#   threshold           = 1
#   comparison_operator = "GreaterThanOrEqualToThreshold"
#   dimensions = {
#     LoadBalancer = aws_lb.web.arn_suffix
#     TargetGroup  = aws_lb_target_group.web.arn_suffix
#   }
#   alarm_actions = [aws_sns_topic.alerts.arn]
# }
# # Email alerts when account spending reaches the configured budget.
# resource "aws_budgets_budget" "monthly" {
#   name         = "${var.project_name}-monthly"
#   budget_type  = "COST"
#   limit_amount = tostring(var.monthly_budget_usd)
#   limit_unit   = "USD"
#   time_unit    = "MONTHLY"
#   notification {
#     comparison_operator        = "GREATER_THAN"
#     threshold                  = 80
#     threshold_type             = "PERCENTAGE"
#     notification_type          = "ACTUAL"
#     subscriber_email_addresses = [var.alert_email]
#   }
# }

# ============================================================
# PHASE 12 - Private AWS service connectivity (DISABLED)
# ============================================================
# # S3 gateway endpoint routes S3 traffic without using the NAT Gateway.
# data "aws_region" "current" {}
# resource "aws_vpc_endpoint" "s3" {
#   vpc_id            = aws_vpc.production.id
#   service_name      = "com.amazonaws.${data.aws_region.current.region}.s3"
#   vpc_endpoint_type = "Gateway"
#   route_table_ids   = [aws_route_table.private.id]
# }

# ============================================================
# PHASE 13 - Transit Gateway and multi-VPC connectivity (DISABLED)
# ============================================================
# # Separate development and shared-services networks use non-overlapping CIDRs.
# resource "aws_vpc" "development" {
#   cidr_block           = var.development_vpc_cidr
#   enable_dns_support   = true
#   enable_dns_hostnames = true
#   tags = { Name = "${var.project_name}-development" }
# }
# resource "aws_vpc" "shared" {
#   cidr_block           = var.shared_services_vpc_cidr
#   enable_dns_support   = true
#   enable_dns_hostnames = true
#   tags = { Name = "${var.project_name}-shared" }
# }
# locals {
#   spoke_vpcs = {
#     development = { id = aws_vpc.development.id, cidr = var.development_vpc_cidr }
#     shared      = { id = aws_vpc.shared.id, cidr = var.shared_services_vpc_cidr }
#   }
# }
# resource "aws_subnet" "spoke" {
#   for_each          = local.spoke_vpcs
#   vpc_id            = each.value.id
#   cidr_block        = cidrsubnet(each.value.cidr, 8, 1)
#   availability_zone = data.aws_availability_zones.available.names[0]
# }
# resource "aws_ec2_transit_gateway" "hub" {
#   description = "${var.project_name} multi-VPC routing hub"
#   tags = { Name = "${var.project_name}-tgw" }
# }
# resource "aws_ec2_transit_gateway_vpc_attachment" "production" {
#   subnet_ids         = aws_subnet.private[*].id
#   transit_gateway_id = aws_ec2_transit_gateway.hub.id
#   vpc_id             = aws_vpc.production.id
# }
# resource "aws_ec2_transit_gateway_vpc_attachment" "spoke" {
#   for_each           = local.spoke_vpcs
#   subnet_ids         = [aws_subnet.spoke[each.key].id]
#   transit_gateway_id = aws_ec2_transit_gateway.hub.id
#   vpc_id             = each.value.id
# }
# # Production private workloads route to both connected spoke networks.
# resource "aws_route" "production_to_spoke" {
#   for_each               = local.spoke_vpcs
#   route_table_id         = aws_route_table.private.id
#   destination_cidr_block = each.value.cidr
#   transit_gateway_id     = aws_ec2_transit_gateway.hub.id
#   depends_on             = [aws_ec2_transit_gateway_vpc_attachment.production, aws_ec2_transit_gateway_vpc_attachment.spoke]
# }
# resource "aws_route_table" "spoke" {
#   for_each = local.spoke_vpcs
#   vpc_id   = each.value.id
# }
# resource "aws_route_table_association" "spoke" {
#   for_each       = local.spoke_vpcs
#   subnet_id      = aws_subnet.spoke[each.key].id
#   route_table_id = aws_route_table.spoke[each.key].id
# }
# resource "aws_route" "spoke_to_production" {
#   for_each               = local.spoke_vpcs
#   route_table_id         = aws_route_table.spoke[each.key].id
#   destination_cidr_block = var.vpc_cidr
#   transit_gateway_id     = aws_ec2_transit_gateway.hub.id
#   depends_on             = [aws_ec2_transit_gateway_vpc_attachment.production, aws_ec2_transit_gateway_vpc_attachment.spoke]
# }
# # Spokes communicate with production; direct spoke-to-spoke routes are omitted.

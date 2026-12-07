# PHASE 1 - Production VPC outputs
output "production_vpc_id" {
  description = "ID of the NexPay production VPC"
  value       = aws_vpc.production.id
}

output "production_vpc_cidr" {
  description = "CIDR block of the production VPC"
  value       = aws_vpc.production.cidr_block
}

# PHASE 2 - Subnet outputs — inspect subnet IDs, CIDRs, and AZs
output "public_subnet_ids" {
  description = "IDs of the two public-designated subnets"
  value       = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  description = "IDs of the two private subnets"
  value       = aws_subnet.private[*].id
}

output "public_subnet_cidrs" {
  description = "CIDR blocks allocated to public subnets"
  value       = aws_subnet.public[*].cidr_block
}

output "private_subnet_cidrs" {
  description = "CIDR blocks allocated to private subnets"
  value       = aws_subnet.private[*].cidr_block
}

output "subnet_availability_zones" {
  description = "The two Availability Zones used for subnet deployment"
  value       = [for subnet in aws_subnet.public : subnet.availability_zone]
}

# ============================================================
# PHASE 3 - Internet and public route outputs

# ============================================================
output "internet_gateway_id" { value = aws_internet_gateway.production.id }
output "public_route_table_id" { value = aws_route_table.public.id }

# ============================================================
# PHASE 4 - NAT and private route outputs
# ============================================================
output "nat_gateway_id" { value = aws_nat_gateway.production.id }
output "private_route_table_id" { value = aws_route_table.private.id }

# ============================================================
# PHASE 5 - Security group identifiers


# ============================================================
output "web_security_group_id" { value = aws_security_group.web.id }
output "app_security_group_id" { value = aws_security_group.app.id }
output "database_security_group_id" { value = aws_security_group.database.id }

# ============================================================
# PHASE 6 - Network ACL identifiers


# ============================================================
output "public_nacl_id" { value = aws_network_acl.public.id }
output "private_nacl_id" { value = aws_network_acl.private.id }

# ============================================================
# PHASE 7 - Web and application instance identifiers


# ============================================================
output "web_instance_ids" { value = aws_instance.web[*].id }
output "app_instance_ids" { value = aws_instance.app[*].id }
output "web_public_ips" { value = aws_instance.web[*].public_ip }
output "app_private_ips" { value = aws_instance.app[*].private_ip }

# PHASE 8 - Load balancer (DISABLED)
# output "alb_dns_name" { value = aws_lb.web.dns_name }

# PHASE 9 - Auto Scaling (DISABLED)
# output "web_autoscaling_group" { value = aws_autoscaling_group.web.name }

# PHASE 10 - RDS (DISABLED)
# output "database_subnet_ids" { value = aws_subnet.database[*].id }
# output "database_endpoint" { value = aws_db_instance.database.endpoint }

# PHASE 11 - Monitoring (DISABLED)
# output "vpc_flow_log_id" { value = aws_flow_log.production.id }
# output "alerts_topic_arn" { value = aws_sns_topic.alerts.arn }

# PHASE 12 - VPC endpoints (DISABLED)
# output "s3_endpoint_id" { value = aws_vpc_endpoint.s3.id }

# PHASE 13 - Transit Gateway (DISABLED)
# output "transit_gateway_id" { value = aws_ec2_transit_gateway.hub.id }
# output "development_vpc_id" { value = aws_vpc.development.id }
# output "shared_vpc_id" { value = aws_vpc.shared.id }

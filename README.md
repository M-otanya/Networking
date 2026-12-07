# NexPay — AWS Networking Infrastructure

NexPay is a practical infrastructure-as-code project that demonstrates how to build the networking foundation for a secure, scalable, three-tier application on Amazon Web Services using Terraform.

The project addresses a common cloud architecture challenge: application components must communicate reliably without exposing internal services or databases directly to the public internet. It provides a repeatable way to provision a dedicated virtual network, separate internet-facing and internal workloads, control network traffic, and deploy compute resources within clearly defined security boundaries.

The architecture uses an Amazon VPC across multiple Availability Zones, public and private subnets, an Internet Gateway, outbound connectivity for private workloads through NAT, route tables, security groups, network access control lists, and EC2 launch templates. The web tier is internet-facing, the application tier runs on private subnets, and the database tier is represented by a restricted network security boundary.

Terraform enables the infrastructure to be reviewed, version-controlled, reproduced, and maintained consistently. The repository is also a hands-on teaching reference for AWS networking, Terraform configuration, and operational verification.

**Technology:** AWS, Terraform, Amazon VPC, EC2, AWS networking and GitHub.

**Security and cost:** Do not commit credentials, `terraform.tfvars`, Terraform state or saved plan files. AWS networking and compute services, including NAT Gateways, public IPv4 addresses and EC2 instances, may incur charges. Review proposed changes before applying them.

## Implementation phases

| Phase | Components | Configuration |
|---|---|---|
| 1 | VPC and DNS | Enabled |
| 2 | Public and private subnets across two AZs | Enabled |
| 3 | Internet Gateway and public routes | Enabled |
| 4 | Elastic IP, NAT Gateway and private routes | Enabled |
| 5 | Web, application and database security groups | Enabled |
| 6 | Public and private network ACLs | Enabled |
| 7 | EC2 launch templates and web/application instances | Enabled |
| 8 | Application Load Balancer, listener, targets and health checks | Commented |
| 9 | EC2 Auto Scaling and CPU target tracking | Commented |
| 10 | Isolated database subnets and PostgreSQL RDS | Commented |
| 11 | VPC Flow Logs, CloudWatch alarms, SNS and budget alerts | Commented |
| 12 | S3 gateway VPC endpoint | Commented |
| 13 | Transit Gateway and multi-VPC routing | Commented |

Enable each later phase together with its corresponding variables and outputs, preserving dependent earlier phases. Phase 9 adds capacity alongside the existing standalone web instances; migrate those instances separately if replacing them with an Auto Scaling group. The public web tier currently allows HTTP directly; restrict access to the ALB and configure HTTPS before production use.

## Local configuration

Copy the example to a local variables file in PowerShell (only if you do not already have one):

```powershell
Copy-Item terraform.tfvars.example terraform.tfvars
```

Set the AWS region and CIDRs to match the existing VPC and Terraform state before planning. Do not change the region for existing resources without planning a migration. Configure AWS credentials locally using an AWS profile or another supported credential source.

```sh
terraform init
terraform validate
terraform plan
```

Review the plan for replacements, deletions and costs before running `terraform apply`. Enabled configuration is not proof of deployed infrastructure. The NAT Gateway and four EC2 instances can incur charges even without the later phases.

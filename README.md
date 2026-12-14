# NexPay — AWS Networking Infrastructure

**Multi-AZ network architecture | Three-tier application foundation | Infrastructure as Code**

![AWS](https://img.shields.io/badge/AWS-232F3E?logo=amazonwebservices&logoColor=white)
![Terraform](https://img.shields.io/badge/Terraform-844FBA?logo=terraform&logoColor=white)
![Amazon VPC](https://img.shields.io/badge/Amazon%20VPC-8C4FFF)
![Amazon EC2](https://img.shields.io/badge/Amazon%20EC2-ED7100)

## Project overview

NexPay demonstrates how to establish a repeatable AWS networking foundation for a scalable three-tier application. The infrastructure separates internet-facing web servers, private application workloads and a database security boundary, using Terraform to make network configuration reviewable and reproducible.

The project addresses network isolation, controlled connectivity, outbound internet access, multi-AZ workload placement and incremental infrastructure expansion. It includes optional configurations for load balancing, automatic scaling, database hosting, observability and multi-VPC connectivity.

## Infrastructure architecture

![NexPay multi-AZ architecture](docs/architecture.svg)

The diagram uses the example CIDR configuration. Solid resource boundaries represent enabled configuration; dashed database and load-balancing components represent optional phases. Enabled configuration does not establish that infrastructure is currently deployed.

### Network addressing

| Network | Availability Zone A | Availability Zone B |
| --- | --- | --- |
| Public web tier | 10.10.1.0/24 | 10.10.2.0/24 |
| Private application tier | 10.10.11.0/24 | 10.10.12.0/24 |
| Isolated database tier (optional) | 10.10.21.0/24 | 10.10.22.0/24 |

Production VPC: `10.10.0.0/16`. Actual AZ names are discovered from the selected AWS region.

### Traffic flow

- **Inbound:** Internet → Internet Gateway → public web EC2 on HTTP port 80. When phase 8 is enabled, the ALB provides an additional entry point to healthy web targets.
- **Internal:** Web tier → private application tier on TCP 8080, using the VPC local route and security group references. NAT is not involved in this path.
- **Database:** Application tier → PostgreSQL on TCP 5432 when phase 10 is enabled.
- **Outbound:** Private application instance → private route table → NAT Gateway in the first public subnet → Internet Gateway → internet. Unsolicited internet connections cannot be initiated through the NAT Gateway.

The EC2 instances host simple demonstration HTTP services; they do not implement an actual payment system or application proxy.

## Infrastructure components

| AWS service | Responsibility |
| --- | --- |
| Amazon VPC | Isolated virtual network and DNS |
| Public/private subnets | Workload segmentation across two AZs |
| Internet Gateway | Public internet connectivity |
| NAT Gateway and Elastic IP | Private workload outbound connectivity |
| Route tables | Network traffic forwarding |
| Security groups | Stateful tier-level access rules |
| Network ACLs | Stateless subnet-level controls |
| EC2 and launch templates | Repeatable web and application compute |
| Application Load Balancer (optional) | HTTP traffic distribution and health checks |
| EC2 Auto Scaling (optional) | CPU-based capacity adjustment |
| Amazon RDS (optional) | Private PostgreSQL database |
| CloudWatch, SNS and Budgets (optional) | Network visibility and operational alerts |
| S3 gateway endpoint (optional) | Private S3 connectivity |
| Transit Gateway (optional) | Hub-based multi-VPC routing |

## Implementation phases

| Phase | Infrastructure | Configuration |
| --- | --- | --- |
| 1 | VPC and DNS | Enabled |
| 2 | Public/private subnets across two AZs | Enabled |
| 3 | Internet Gateway and public routes | Enabled |
| 4 | Elastic IP, NAT Gateway and private routes | Enabled |
| 5 | Three-tier security groups | Enabled |
| 6 | Public/private NACLs | Enabled |
| 7 | EC2 launch templates and instances | Enabled |
| 8 | Application Load Balancer | Commented |
| 9 | EC2 Auto Scaling | Commented |
| 10 | Isolated database subnets and RDS | Commented |
| 11 | Flow Logs, CloudWatch, SNS and Budgets | Commented |
| 12 | S3 gateway VPC endpoint | Commented |
| 13 | Transit Gateway and multi-VPC routing | Commented |

Enable later phases in dependency order, including the associated variables and outputs where applicable. Phase 9 adds Auto Scaling capacity alongside the standalone web instances; replacing them requires a separate migration.

## Security and controlled access

| Destination | Allowed source | Port |
| --- | --- | --- |
| Web tier | Public IPv4 internet | TCP 80 |
| Application tier | Web security group | TCP 8080 |
| Database boundary | Application security group | TCP 5432 |

Security groups are stateful; network ACLs are stateless. The current custom NACLs allow all traffic, leaving tier-level restrictions to security groups.

### External tester access — recommended extension

For controlled development or testing access, route testers through a corporate VPN with a known public egress IP. Restrict the internet-facing ALB security group to that address using a /32 CIDR (or the approved corporate CIDR). Restrict web instance ingress to the ALB security group to prevent direct-access bypass. Enable HTTPS using a suitable certificate.

An authorized tester can reach the ALB through the approved egress address; a tester using an unapproved address cannot establish the connection. The ALB reaches its targets through private VPC routing, not through NAT.

This is a recommended access pattern, not a feature enabled in the current Terraform code. The existing public web security group permits unrestricted HTTP.

## Repository structure

```text
Networking/
├── main.tf                    # Phased AWS resources
├── variables.tf               # Input definitions
├── terraform.tfvars.example   # Example deployment configuration
├── outputs.tf                 # Resource IDs and endpoints
├── providers.tf               # AWS provider configuration
├── versions.tf                # Terraform/provider requirements
├── .terraform.lock.hcl        # Provider version lock
├── docs/
│   └── architecture.svg       # Infrastructure diagram
└── README.md
```

## Deployment

Install Terraform and AWS CLI, then authenticate using an AWS profile or temporary credentials with appropriate permissions.

```powershell
git clone https://github.com/M-otanya/Networking.git
cd Networking
aws sts get-caller-identity
```

If a local variables file does not already exist:

```powershell
Copy-Item terraform.tfvars.example terraform.tfvars
```

Review the AWS region, VPC and subnet CIDRs and instance size. For an existing deployment, preserve its region and state configuration unless deliberately planning a migration.

```powershell
terraform init
terraform validate
terraform plan
terraform apply
terraform output
```

Inspect the plan for unexpected replacement, deletion and costs before approving it. Never commit credentials, local tfvars, Terraform state or saved plans.

## Verification

| Check | Expected result |
| --- | --- |
| VPC and subnets | Two public and two private subnets in two AZs |
| Public route table | Default route through Internet Gateway |
| Private route table | Default route through NAT Gateway |
| Web EC2 | HTTP response from public IP after initialization |
| Private application EC2 | No public IPv4 address; application port restricted to web SG |
| Database SG | PostgreSQL ingress restricted to application SG |
| Optional ALB | Healthy registered targets when enabled |

Use Terraform outputs and the AWS console to verify resource IDs and routing. To test a web server from PowerShell:

```powershell
terraform output web_public_ips
curl.exe http://<WEB_PUBLIC_IP>
```

## Production and cost considerations

- A single NAT Gateway is cost-conscious but creates an AZ dependency and possible cross-AZ charges; use per-AZ NAT and routes when availability requirements justify it.
- Restrict web ingress to the ALB, add HTTPS and move workloads to private subnets where appropriate.
- Configure stricter NACLs only after validating bidirectional and ephemeral-port traffic.
- Enable operational monitoring and budget alerts as required; budgets are not hard spending caps.
- Optional RDS defaults to single-AZ in the example; evaluate Multi-AZ, backups and recovery requirements.
- Use non-overlapping CIDRs for connected VPCs. Phase 13 does not configure direct spoke-to-spoke routes.
- NAT Gateway, public IPv4 addresses, EC2 and optional infrastructure can incur recurring charges.
- This is a reference implementation; production readiness and live deployment tests have not been independently verified for this documentation update.

### Cleanup

Review the destroy plan, preserve required data and snapshots, and confirm that the selected state belongs to the intended environment.

```powershell
terraform plan -destroy
terraform destroy
```

## References

- [Amazon VPC documentation](https://docs.aws.amazon.com/vpc/)
- [Amazon EC2 documentation](https://docs.aws.amazon.com/ec2/)
- [Elastic Load Balancing](https://docs.aws.amazon.com/elasticloadbalancing/)
- [AWS Transit Gateway](https://docs.aws.amazon.com/vpc/latest/tgw/)
- [Terraform AWS provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)

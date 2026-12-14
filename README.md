# NexPay — AWS Networking Infrastructure

**Multi-AZ network architecture | Secure workload segmentation | Infrastructure as Code**

![AWS](https://img.shields.io/badge/AWS-232F3E?logo=amazonwebservices&logoColor=white)
![Terraform](https://img.shields.io/badge/Terraform-844FBA?logo=terraform&logoColor=white)
![Amazon VPC](https://img.shields.io/badge/Amazon%20VPC-8C4FFF)
![Amazon EC2](https://img.shields.io/badge/Amazon%20EC2-ED7100)

## Project overview

NexPay is an AWS networking and infrastructure-as-code project designed to establish a secure, scalable three-tier application environment across multiple Availability Zones and interconnected VPCs. Terraform provides repeatable infrastructure provisioning, while AWS networking, compute, database and monitoring services form a unified architecture.

## Problem the project solves

Organizations need to expose applications to customers without exposing internal services or sensitive databases directly to the internet. They also need to handle changing traffic demand, connect isolated environments, monitor network activity and avoid inconsistent manual infrastructure configuration.

NexPay addresses these challenges through:

- **Network isolation:** separate public web, private application and isolated database subnets.
- **Controlled communication:** security group references and subnet-level network ACLs define network boundaries.
- **Reliable application delivery:** an Application Load Balancer distributes requests across healthy web instances, with Auto Scaling responding to CPU demand.
- **Private connectivity:** NAT provides outbound internet access, an S3 gateway endpoint provides private AWS service access, and Transit Gateway connects production, development and shared-services networks.
- **Protected data storage:** PostgreSQL on Amazon RDS uses private connectivity, encrypted storage, managed credentials and automated backups.
- **Operational visibility:** VPC Flow Logs, CloudWatch, SNS and AWS Budgets provide network telemetry, health alerts and spending notifications.
- **Infrastructure consistency:** Terraform defines the environment in version-controlled configuration, reducing manual provisioning and configuration drift.

## Infrastructure architecture

![NexPay multi-AZ architecture](docs/architecture.svg)

The diagram presents the complete target architecture defined by the project, using the repository's example CIDRs. The Terraform plan is the authoritative view of resources selected for any individual deployment.

### Network addressing

| Network | Availability Zone A | Availability Zone B |
| --- | --- | --- |
| Public web tier | 10.10.1.0/24 | 10.10.2.0/24 |
| Private application tier | 10.10.11.0/24 | 10.10.12.0/24 |
| Isolated database tier | 10.10.21.0/24 | 10.10.22.0/24 |

Production VPC: `10.10.0.0/16`. Development VPC: `10.20.0.0/16`. Shared-services VPC: `10.30.0.0/16`. Actual AZ names are discovered from the selected AWS region.

### Traffic flow

- **Application delivery:** Internet → Internet Gateway → Application Load Balancer → HTTP target group → web EC2 instances on port 80.
- **Internal application traffic:** Web tier → private application tier on TCP 8080 using local VPC routing and security group references.
- **Database traffic:** Application tier → private PostgreSQL RDS endpoint on TCP 5432.
- **Internet egress:** Private application subnets → NAT Gateway with Elastic IP → Internet Gateway → internet.
- **AWS service access:** Private route table → S3 gateway VPC endpoint → Amazon S3, without traversing NAT.
- **Inter-VPC communication:** Production private subnets → Transit Gateway → development or shared-services VPC, with return routes to production. Direct spoke-to-spoke routing is not defined.
- **Monitoring:** VPC Flow Logs deliver network metadata to CloudWatch Logs; ALB health alarms publish to SNS, and AWS Budgets sends spending notifications.

The compute workloads serve simple demonstration HTTP endpoints; this is an infrastructure project rather than a payment-processing application or implemented web-to-app proxy.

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
| Application Load Balancer | HTTP listeners, target groups and health checks |
| EC2 Auto Scaling | Multi-AZ web capacity and CPU target tracking |
| Amazon RDS PostgreSQL | Encrypted database storage, backups and private connectivity |
| AWS Secrets Manager | RDS-managed master credentials |
| VPC Flow Logs and CloudWatch | Network telemetry and unhealthy-target alarms |
| Amazon SNS and AWS Budgets | Operational and spending notifications |
| S3 gateway VPC endpoint | Private routing to Amazon S3 |
| AWS Transit Gateway | Hub-and-spoke routing between three VPCs |

## Security and controlled access

| Destination | Allowed source | Port |
| --- | --- | --- |
| Web tier | Public IPv4 internet | TCP 80 |
| Application tier | Web security group | TCP 8080 |
| Database boundary | Application security group | TCP 5432 |

Security groups are stateful; network ACLs are stateless. The current custom NACLs allow all traffic, leaving tier-level restrictions to security groups.

The database tier uses isolated subnets with local routes, a DB subnet group and a security group that permits PostgreSQL from the application tier. The RDS configuration supports Multi-AZ deployment, encrypted storage and seven-day backup retention.

The web security group currently permits direct HTTP from the internet. Restricting web ingress to the ALB security group and configuring HTTPS are recommended hardening measures. For controlled tester access, a corporate VPN with a fixed public egress address can be allowlisted at the ALB security group; this is a design recommendation, not an existing restriction.

Auto Scaling uses the web launch template and CPU target tracking at 60%. Standalone web instances and the scaling group can coexist in the target group.

## Repository structure

```text
Networking/
├── main.tf                    # AWS networking resources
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
| VPC and subnets | Public, private application and isolated database networks across two AZs |
| Public route table | Default route through Internet Gateway |
| Private route table | Default route through NAT Gateway |
| Web EC2 | HTTP response from public IP after initialization |
| Private application EC2 | No public IPv4 address; application port restricted to web SG |
| Database SG | PostgreSQL ingress restricted to application SG |
| Load balancing | Healthy HTTP targets and working ALB DNS |
| Auto Scaling | Desired capacity and CPU target tracking |
| RDS | Private endpoint, encrypted storage and backups |
| Monitoring | Flow logs, health alarm and confirmed SNS subscription |
| S3 endpoint | Gateway endpoint route in private route table |
| Transit Gateway | Attachments and bidirectional production-to-spoke routes |

Use Terraform outputs and the AWS console to verify resources present in the selected deployment. To test a web server from PowerShell:

```powershell
terraform output web_public_ips
curl.exe http://<WEB_PUBLIC_IP>
```

## Operational and cost considerations

- The shared NAT Gateway creates an Availability Zone dependency and may incur cross-AZ data transfer charges.
- Public web instances accept HTTP on port 80; private application instances accept TCP 8080 from the web security group.
- NAT Gateway, public IPv4 addresses, EC2, ALB, RDS, monitoring and Transit Gateway can incur recurring charges.
- AWS Budgets provides notifications rather than a hard spending cap.
- The example RDS setting is single-AZ; database Multi-AZ is configurable.
- Review Terraform plans before applying changes and inspect the AWS console to verify the resulting resources.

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
- [Amazon RDS](https://docs.aws.amazon.com/rds/)
- [AWS Transit Gateway](https://docs.aws.amazon.com/vpc/latest/tgw/)
- [Terraform AWS provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)

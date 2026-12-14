# NexPay — AWS Networking Infrastructure

**Multi-AZ network architecture | Secure workload segmentation | Infrastructure as Code**

![AWS](https://img.shields.io/badge/AWS-232F3E?logo=amazonwebservices&logoColor=white)
![Terraform](https://img.shields.io/badge/Terraform-844FBA?logo=terraform&logoColor=white)
![Amazon VPC](https://img.shields.io/badge/Amazon%20VPC-8C4FFF)
![Amazon EC2](https://img.shields.io/badge/Amazon%20EC2-ED7100)

## Project overview

NexPay provisions a secure, repeatable AWS networking foundation for web and application workloads using Terraform. The architecture separates public-facing services from private application servers across two Availability Zones, with dedicated routing and access controls.

## Problem the project solves

Applications need to remain accessible to users without exposing internal workloads directly to the internet. Manually configuring cloud networks can also introduce inconsistent routing, excessive permissions and configuration drift.

NexPay addresses these challenges through:

- **Network isolation:** public web servers and private application servers occupy separate subnets.
- **Controlled communication:** security group references restrict application access to the web tier and establish a database access boundary.
- **Private outbound connectivity:** a NAT Gateway allows private instances to reach external services without assigning them public IP addresses.
- **Multi-AZ placement:** web and application instances are distributed across two Availability Zones.
- **Repeatable provisioning:** Terraform defines the infrastructure in version-controlled configuration, reducing manual setup and configuration drift.

## Infrastructure architecture

![NexPay multi-AZ architecture](docs/architecture.svg)

The diagram illustrates the network topology using the repository's example CIDR configuration.

### Network addressing

| Network | Availability Zone A | Availability Zone B |
| --- | --- | --- |
| Public web tier | 10.10.1.0/24 | 10.10.2.0/24 |
| Private application tier | 10.10.11.0/24 | 10.10.12.0/24 |

Production VPC: `10.10.0.0/16`. Actual AZ names are discovered from the selected AWS region.

### Traffic flow

- **Inbound:** Internet → Internet Gateway → public web EC2 on HTTP port 80.
- **Internal:** Web tier → private application tier on TCP 8080, using the VPC local route and security group references. NAT is not involved in this path.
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

## Security and controlled access

| Destination | Allowed source | Port |
| --- | --- | --- |
| Web tier | Public IPv4 internet | TCP 80 |
| Application tier | Web security group | TCP 8080 |
| Database boundary | Application security group | TCP 5432 |

Security groups are stateful; network ACLs are stateless. The current custom NACLs allow all traffic, leaving tier-level restrictions to security groups.

The database security group defines a PostgreSQL access boundary; no database server is provisioned by the active configuration.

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
| VPC and subnets | Two public and two private subnets in two AZs |
| Public route table | Default route through Internet Gateway |
| Private route table | Default route through NAT Gateway |
| Web EC2 | HTTP response from public IP after initialization |
| Private application EC2 | No public IPv4 address; application port restricted to web SG |
| Database SG | PostgreSQL ingress restricted to application SG |

Use Terraform outputs and the AWS console to verify resource IDs and routing. To test a web server from PowerShell:

```powershell
terraform output web_public_ips
curl.exe http://<WEB_PUBLIC_IP>
```

## Operational and cost considerations

- The shared NAT Gateway creates an Availability Zone dependency and may incur cross-AZ data transfer charges.
- Public web instances accept HTTP on port 80; private application instances accept TCP 8080 from the web security group.
- NAT Gateway, public IPv4 addresses and EC2 instances can incur recurring charges.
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
- [Terraform AWS provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)

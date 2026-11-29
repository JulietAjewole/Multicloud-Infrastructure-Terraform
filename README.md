<p align="center">
  <img
    src="aws/app/static/ajewole-juliet-modupe.jpg"
    alt="Portrait of Ajewole Juliet Modupe"
    width="170">
</p>

<h1 align="center">Production Multicloud Infrastructure</h1>

<p align="center">
  <strong>Produced by Ajewole Juliet Modupe</strong><br>
  A production-minded cloud platform built with Terraform.
</p>

<p align="center">
  <a href="https://d2nnhqxwnjz85t.cloudfront.net/">Live application (HTTPS)</a>
  &nbsp;·&nbsp;
  <a href="https://d2nnhqxwnjz85t.cloudfront.net/health">Database health</a>
  &nbsp;·&nbsp;
  <a href="docs/aws.md">AWS architecture and operations</a>
</p>

---

## About the project

This repository demonstrates how infrastructure-as-code can support a secure, observable application platform. The deployed AWS environment combines segmented networking, private compute and data tiers, managed identity, database-backed health checks, and controlled blue/green delivery.

AWS is currently deployed and serving the application. Azure and Google Cloud Platform (GCP) configurations are included for future work, but are **not deployed**.

## Current deployment

| Environment | Status |
|---|---|
| AWS (`eu-north-1`) | Live; the green Auto Scaling Group serves production traffic. The previous blue target is retained for rollback. |
| Azure | Terraform configuration only; not deployed. |
| GCP | Terraform configuration only; not deployed. Deployment remains gated on review of the irreversible 30-day Cloud Storage retention policy. |

CloudFront provides the public HTTPS endpoint and redirects viewer HTTP requests to HTTPS. The ALB accepts origin traffic from CloudFront plus approved direct-access CIDRs in the local, ignored `aws/terraform.tfvars`.

## Visual architecture guide

These original diagrams explain the **deployed AWS design**. They are not depictions of the undeployed Azure or GCP configurations.

### 1. Request path and network layers

![Browsers connect to CloudFront over HTTPS on port 443. CloudFront forwards HTTP on port 80 to the public load balancer. Direct load balancer HTTP access is limited to approved CIDRs. The load balancer sends HTTP on port 8080 to private EC2, which connects to private PostgreSQL over TLS on port 5432.](aws/app/static/aws-platform-architecture.svg)

Browser traffic enters through CloudFront over HTTPS on port 443, then CloudFront forwards to the public Application Load Balancer over HTTP on port 80. Direct ALB HTTP access is restricted to approved CIDRs. The ALB sends HTTP on port 8080 to healthy instances in the green Auto Scaling Group, and the application connects to PostgreSQL over TLS on port 5432. Every protocol and port is kept within its corresponding tier; private AWS service endpoints keep management and asset traffic off the public internet, while the NAT Gateway provides private-subnet internet egress.

### 2. Identity and data boundaries

![Permissions for the application EC2 role, database provisioner Lambda, and application database principal.](aws/app/static/identity-and-data-boundaries.svg)

The application role reads the application database secret and four named S3 objects: the creator portrait and three diagrams. A separate Lambda provisioner reads the RDS master secret and creates the application database principal. It explicitly grants database `CONNECT` and adds no application-specific schema, table, or role-management grants; PostgreSQL's default `PUBLIC` privileges are not changed.

### 3. Health-checked release flow

![Review, refresh green capacity, verify the database-backed health check, and serve traffic from green while retaining the blue target for rollback.](aws/app/static/green-release-flow.svg)

The release sequence emphasizes plan review, healthy capacity, a database-backed `/health` check, and a rollback path. Green currently serves production traffic; the previous blue target is retained while the release is observed.

### What the platform includes

- **Network boundaries:** a VPC with public load-balancer/NAT subnets and private application/database subnets.
- **Application delivery:** CloudFront provides public HTTPS; the Application Load Balancer routes requests to a private EC2 Auto Scaling Group. Green is active; blue remains available as a rollback target.
- **Health-aware releases:** `/health` checks PostgreSQL connectivity and is used by the target group. Instance refresh uses healthy-capacity safeguards and automatic rollback.
- **Private data access:** PostgreSQL RDS is not publicly accessible. The application uses a dedicated database credential; the isolated provisioner is responsible for reading the master secret.
- **Private presentation assets:** the application serves the creator portrait and three architecture diagrams from individually scoped S3 objects. The bucket blocks public access, encrypts data at rest, and the EC2 role can read only these four assets.
- **Operations and observability:** Systems Manager access without SSH, VPC endpoints, VPC Flow Logs, CloudWatch logs/alarms, and optional SNS email notifications.

### Application endpoints

| Path | Purpose |
|---|---|
| `/` | Responsive project overview with live database status and creator profile. |
| `/health` | Database-backed health check. Returns `200` when PostgreSQL is reachable and `503` when it is unavailable. |

## Security and operational notes

- Direct ALB web access is restricted to explicitly configured IPv4 CIDRs; CloudFront is the public HTTPS entry point.
- The public endpoint uses CloudFront's AWS-managed certificate and redirects HTTP viewers to HTTPS. CloudFront-to-ALB and ALB-to-EC2 hops remain HTTP; end-to-end TLS requires an owned domain and ACM certificates.
- EC2 and RDS run in private subnets. RDS has no public endpoint.
- EC2 requires IMDSv2 and uses an encrypted root volume. Administration uses Systems Manager rather than SSH.
- The application role can read only its database secret and the four named presentation assets. It cannot read the RDS master secret.
- The database provisioner explicitly grants the app role `CONNECT` and adds no application-specific schema, table, or role-management grants. PostgreSQL's default `PUBLIC` privileges are not revoked.
- RDS is single-AZ, and a NAT Gateway, database, load balancer, and overlapping blue/green capacity incur ongoing AWS charges. Review cost before changing capacity or retiring resources.
- CloudFront has usage-based request and data-transfer charges; review AWS pricing as traffic grows.
- Review every Terraform plan before production changes. Do not remove the blue rollback resources until green has been observed and rollback is no longer needed.

## Getting started

### Application tests

Run from the repository root in PowerShell:

```powershell
python -m pip install -r .\aws\app\requirements.txt
python -m unittest discover -s .\aws\app -p "test_*.py" -v
python .\aws\app\db_provisioner\build_package.py
```

The test suite covers the homepage, portrait delivery, database health behavior, and the database-principal provisioner.

### Terraform workflow

From the repository root:

```powershell
terraform fmt -check -recursive
Set-Location .\aws
terraform init
terraform validate
terraform plan -out .\.terraform\review.tfplan
terraform show -no-color .\.terraform\review.tfplan
```

Review the entire plan, including replacements, traffic changes, instance refreshes, and cost, before applying. Production applies require explicit approval:

```powershell
terraform apply .\.terraform\review.tfplan
```

Create or update the ignored local `terraform.tfvars` without overwriting existing settings. At minimum, set `web_ingress_cidrs` to your approved IPv4 CIDR(s). The current deployed environment also keeps `active_app_color = "green"` so a routine plan does not switch production traffic back to blue. The variable default is blue for a safer initial deployment.

Do not run `terraform destroy` against the production state. The RDS instance has deletion protection and `prevent_destroy`; follow the database recovery policy for any intentional removal.

## Repository map

```text
aws/
  app/                 Python application, static homepage, tests, and DB provisioner
  app-assets.tf        Private S3 presentation assets and scoped EC2 access
  autoscaling.tf       Launch template and green Auto Scaling Group
  alb.tf               Load balancer, target groups, and green preview routing
  database-provisioner.tf
                       Isolated Lambda that creates the app database principal
  iam.tf               EC2 role, instance profile, and database-secret access
  *.tf                 AWS network, database, security, and monitoring resources
azure/                 Undeployed Azure Terraform configuration
gcp/                   Undeployed GCP Terraform configuration
docs/                  Cloud architecture and deployment guides
.github/workflows/     Terraform and application CI
```

## Continuous integration

GitHub Actions runs focused AWS application tests, builds the database-provisioner package, checks Terraform formatting, validates the AWS/Azure/GCP configurations, and scans Terraform with Checkov.

- [Terraform CI workflow](.github/workflows/terraform-ci.yml)
- [GitHub Pages showcase workflow](.github/workflows/deploy-pages.yml)
- [Workflow runs](https://github.com/JulietAjewole/Production-Multicloud-Infrastructure/actions)

The Pages workflow publishes a static showcase on pushes to `main` or by manual
dispatch. In GitHub repository settings, set Pages **Build and deployment** source
to **GitHub Actions**. The showcase does not run the database health check; use
the AWS application link for live status. To build it locally, run
`python .\scripts\build_pages.py .\site`.

## Cloud-specific guides

- [AWS architecture, security, monitoring, and deployment](docs/aws.md)
- [Azure security and deployment notes](docs/azure.md)
- [GCP logging configuration and deployment gate](docs/gcp.md)

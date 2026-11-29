# AWS Architecture and Deployment Guide

## Overview

The AWS deployment creates an application environment in `eu-north-1` with:

- A public Application Load Balancer
- A private EC2 application tier
- A private PostgreSQL RDS instance
- Internet egress through a NAT Gateway
- Private AWS service connectivity through VPC endpoints
- CloudWatch logs, metrics, and SNS alarms
- AWS-managed RDS credentials in Secrets Manager

The VPC uses a `10.0.0.0/16` address space.

## Architecture

```mermaid
flowchart LR
    User[Internet user] -->|HTTPS:443| CF[CloudFront public edge]
    CF -->|HTTP:80| ALB[Public Application Load Balancer]
    CIDRs[Approved direct IPv4 CIDRs] -->|HTTP:80| ALB
    ALB -->|HTTP:8080| EC2[Private EC2 application host]
    EC2 -->|PostgreSQL:5432| RDS[(Private PostgreSQL RDS)]
    VPC[VPC traffic] --> FlowLogs[CloudWatch VPC Flow Logs]
    EC2 -->|HTTPS| SSM[SSM endpoints]
    EC2 -->|HTTPS| SM[Secrets Manager endpoint]
    EC2 -->|Outbound| NAT[NAT Gateway]
    NAT --> IGW[Internet Gateway]
    IGW --> Internet[Internet]

    subgraph Public subnets
        ALB
        NAT
    end

    subgraph Private subnets
        EC2
        RDS
        SSM
        SM
    end
```

## Terraform organization

The AWS root configuration is in `aws/`.

| File | Responsibility |
|---|---|
| `providers.tf` | AWS provider and Terraform requirements |
| `variables.tf` | Region, environment, network, compute, RDS, and alarm variables |
| `main.tf` | VPC, subnets, route tables, NAT Gateway, and route associations |
| `alb.tf` | Internet-facing Application Load Balancer and target group |
| `cloudfront.tf` | Public HTTPS edge, HTTP-to-HTTPS redirect, and cache policies |
| `ec2.tf` | Private EC2 application instance and user data service |
| `rds.tf` | DB subnet group and PostgreSQL RDS instance |
| `security-groups.tf` | Tier and service security groups |
| `iam.tf` | EC2 instance profile and secret-read IAM policy |
| `app-assets.tf` | Private encrypted app-asset bucket and least-privilege EC2 access |
| `endpoints.tf` | SSM, Secrets Manager, and S3 VPC endpoints |
| `monitoring.tf` | CloudWatch log groups, SNS topic, and RDS alarms |
| `outputs.tf` | VPC, instance, endpoint, and security group outputs |

The AWS configuration is currently a deployable root module rather than a collection of reusable child modules. The `aws/modules/` directory is retained for future extraction of networking, compute, security, and database components.

## Network design

- Two public subnets provide ALB and NAT placement.
- Public subnets do not auto-assign public IPv4 addresses to launched instances; the ALB and NAT Gateway receive only their required public addresses.
- Subnet placement is pinned to the stable Availability Zone IDs `eun1-az1` and `eun1-az2`; update `availability_zone_ids` when changing the AWS region.
- Two private subnets provide EC2 and RDS placement.
- The public route table routes `0.0.0.0/0` to the Internet Gateway.
- The private route table routes `0.0.0.0/0` to the NAT Gateway.
- RDS is not publicly accessible and belongs to a private DB subnet group.
- The VPC default security group has no ingress or egress rules.
- VPC Flow Logs capture all traffic and are retained in CloudWatch Logs for 30 days.
- DNS and SSM/Secrets Manager/S3 service connectivity are available through private network endpoints.

## Compute and application

The EC2 instance uses Amazon Linux 2023, an IMDSv2-only metadata configuration, an encrypted GP3 root volume, and an EC2 instance profile for Systems Manager access.

The Auto Scaling Group launch template deploys the application from the versioned sources in `aws/app/`:

- A responsive HTML/CSS homepage describes the platform, displays live database status, presents the creator portrait, and explains the deployed architecture with three original diagrams.
- The portrait and diagrams are stored in a private S3 bucket encrypted with SSE-S3. EC2 downloads only those four named objects through the VPC S3 endpoint during boot; the application serves them locally, not from a public bucket.
- The Python backend serves the page and a `/health` endpoint.
- `/health` retrieves a dedicated least-privilege app database credential through the EC2 instance role, caches it in memory for five minutes, and runs `SELECT 1` over a TLS-encrypted PostgreSQL connection. It returns HTTP 503 when the database check fails, which keeps the instance out of ALB service until it recovers.
- A systemd service runs the backend as the unprivileged `nobody` user with filesystem protections enabled.
- Python dependencies are installed into an isolated virtual environment during instance initialization.

The ALB target group uses `/health` for target health checks. The app database role is created by a private, one-time Lambda provisioner: only that provisioner can read the RDS master secret; the EC2 role can read only the generated app credential. The provisioner explicitly grants database `CONNECT` and adds no application-specific schema, table, or role-management grants. PostgreSQL's default `PUBLIC` privileges are not revoked. The application does not write to the database or perform schema migrations.

CloudFront provides the public HTTPS URL with its AWS-managed default certificate and redirects viewer HTTP requests to HTTPS. The default `cloudfront.net` certificate uses AWS's default TLS policy; configuring an explicit minimum TLS version requires an owned domain and ACM certificate. The ALB security group permits CloudFront origin-facing addresses on port 80; direct ALB access remains limited to the configured IPv4 allowlist. CloudFront-to-ALB and ALB-to-EC2 hops use HTTP, so TLS is not end-to-end. Encrypting the origin hops requires an owned domain and ACM certificates.

The current deployment routes production traffic to green. The blue target remains available as a rollback option, and `active_app_color = "green"` is persisted in the ignored local `terraform.tfvars`.

For future app changes, review the launch-template and Auto Scaling Group plan before applying. Instance refresh uses ELB health checks, 100% minimum healthy capacity, up to 200% surge capacity, and automatic rollback. Keep the blue target until the green release has been observed and rollback is no longer required; remove legacy resources only in a separate reviewed and approved change.

The ASG uses ELB health checks and a rolling instance refresh with 100% minimum healthy capacity and up to 200% surge capacity. The migration temporarily runs an additional EC2 instance; each future rolling replacement can also briefly surge to two instances. Review the associated cost before applying.

## Database

The RDS resource uses:

- PostgreSQL
- `db.t3.micro` by default
- Private only
- Storage encryption
- 20 GiB GP2 storage
- Daily backup retention for one day
- Automated minor upgrades
- Final snapshot behavior
- Deletion protection
- PostgreSQL and upgrade log exports

Master credentials are generated and managed by RDS in AWS Secrets Manager. The Terraform output exposes only the secret ARN, never the password.

## Security controls

- RDS has no public IP or public endpoint.
- Database ingress is restricted to the application security group on port 5432.
- Direct ALB ingress is limited to the configured web CIDRs; CloudFront origin traffic is allowed from AWS's managed CloudFront origin-facing prefix list.
- EC2 egress is restricted to application, database, endpoint, and package-repository destinations where practical.
- EC2 has no SSH configuration; administration uses AWS Systems Manager Session Manager.
- EC2 metadata service requires IMDSv2.
- RDS storage is encrypted.
- RDS master credentials are stored in AWS Secrets Manager.
- EC2 IAM access is limited to `secretsmanager:GetSecretValue` on the application-only database secret. Only the isolated database-provisioner Lambda can read the RDS master secret.
- EC2 can read only the four named application assets (creator portrait and three diagrams) from the private S3 bucket. S3 public access is blocked and the objects are encrypted at rest.
- CloudWatch log groups retain RDS logs for 30 days.
- RDS exports standard PostgreSQL and upgrade logs to CloudWatch. Verbose query logging (`log_statement=all` and a 1 ms duration threshold) is intentionally not enabled: it can expose sensitive values embedded in SQL and produce excessive log volume and cost.
- Terraform is configured to enable RDS Performance Insights with the default 7-day retention; the in-place change has not been applied and requires explicit approval.
- IAM database authentication remains disabled. AWS requires 300-1000 MiB of additional memory for reliable connectivity, which is not an acceptable risk on this 1-GiB `db.t3.micro`; the application continues to use RDS-managed Secrets Manager credentials.
- The planned Performance Insights configuration uses AWS-managed encryption. A customer-managed KMS key was not approved because it adds recurring cost; no new KMS key is configured.
- The database remains single-AZ. Multi-AZ adds a standby instance and materially increases cost, so it is deferred until the availability requirement and budget are approved.
- RDS Enhanced Monitoring is not enabled; the existing CloudWatch metric alarms cover CPU, storage, and connections without the additional detailed-metrics log volume.
- EC2 one-minute detailed monitoring is deferred to avoid additional CloudWatch cost; standard monitoring remains active.
- EC2 EBS optimization is deferred until a reviewed maintenance window because changing the live instance may require a stop.
- Database alarm notifications use the AWS-managed `alias/aws/sns` key for SNS encryption; no customer-managed key is required.
- ALB invalid-header dropping and deletion protection in production are enabled.

### Explicitly deferred controls

- CloudFront encrypts browser-to-edge traffic and redirects HTTP viewers to HTTPS using its AWS-managed certificate. CloudFront-to-ALB and ALB-to-EC2 traffic remains HTTP; end-to-end TLS is deferred until an owned domain and ACM certificates are available.
- AWS WAF is deferred pending cost and operational review; the internet-facing ALB currently has no WAF protection.
- ALB access logging is deferred pending review of S3 storage cost, retention, and handling of client IP/request data.
- The ALB-to-EC2 target group uses HTTP inside the VPC. The EC2 instance is in private subnets and accepts the application port only from the ALB security group, but this backend hop is not encrypted.
- Checkov's verbose RDS query-logging rule is explicitly excepted for the sensitive-data and log-volume reasons above.
- Checkov's IAM database authentication rule is excepted because the required memory overhead is unsafe for the current database size.
- Checkov's Performance Insights customer-managed-key rule is excepted because the existing key is AWS-managed and no recurring CMK cost has been approved.
- The PostgreSQL and upgrade CloudWatch log groups retain logs for 30 days to limit sensitive-data exposure and storage cost; Checkov's one-year retention recommendation is not an approved retention requirement.
- Checkov's CloudWatch Logs customer-managed-key rule is excepted because the service encrypts logs by default and no additional customer-managed-key cost has been approved.
- VPC Flow Logs also use CloudWatch Logs' AWS-managed encryption and the approved 30-day retention; no customer-managed key or one-year retention change has been approved.
- Checkov's Enhanced Monitoring and Multi-AZ recommendations are deferred pending approval of their cost and availability trade-offs.
- Checkov's ALB HTTPS-listener recommendation is excepted because viewer TLS terminates at CloudFront; the ALB remains an HTTP origin until a custom domain and ACM certificate are configured.
- Checkov's ALB access-logging recommendation is deferred pending the S3 cost, retention, and privacy review.
- Checkov's EC2 detailed-monitoring and EBS-optimization recommendations are deferred pending cost and maintenance-window review.

These are documented Checkov exceptions, not claims that the controls are implemented. Revisit them before treating the ALB as production-ready.

## Monitoring

CloudWatch metric alarms cover:

| Alarm | Metric | Threshold |
|---|---|---|
| CPU | `CPUUtilization` | 80%, for 10 minutes |
| Free storage | `FreeStorageSpace` | 2 GiB or less |
| Connections | `DatabaseConnections` | 80 connections for 10 minutes |

All database alarms publish to an SNS topic named for the project and environment. Email delivery is optional and can be enabled through `database_alarm_email`.

RDS PostgreSQL and upgrade logs are sent to:

- `/aws/rds/instance/production-multicloud-production-postgres/postgresql`
- `/aws/rds/instance/production-multicloud-production-postgres/upgrade`

## Deployment process

Run from the AWS configuration directory:

```powershell
cd aws
terraform init
terraform fmt -recursive
terraform validate
terraform plan -out=tfplan
terraform apply tfplan
```

Set `web_ingress_cidrs` explicitly in the ignored local `terraform.tfvars` file to one or more trusted IPv4 CIDRs before planning. There is intentionally no unrestricted default.

The application source is in `app/`; run its focused tests from `aws/` with:

```powershell
python -m pip install -r .\app\requirements.txt
python -m unittest discover -s .\app -p "test_*.py"
python .\app\db_provisioner\build_package.py
```

The plan intentionally adds the green ASG and database-provisioner resources alongside the existing instance, without moving public traffic from blue. Apply only after reviewing the temporary additional-instance cost. Do not change `active_app_color` until green is verified, and do not remove the legacy instance until after the cutover has been verified.

After deployment:

```powershell
terraform output
terraform output -raw https_site_url
terraform state list
```

Destroy the environment only after disabling the RDS `prevent_destroy` lifecycle or deliberately removing the database according to the organization's recovery policy:

```powershell
terraform destroy
```

## Validation results

Validated on 2026-11-28 in `eu-north-1`:

1. `terraform validate` succeeded.
2. `terraform plan` and subsequent apply reconciled with no unintended infrastructure differences.
3. RDS was available with:
   - Identifier: `production-multicloud-production-postgres`
   - Engine: PostgreSQL
   - Endpoint: private RDS DNS name
   - Port: `5432`
   - Public accessibility: disabled
4. RDS DNS resolved from EC2 and TCP port `5432` was reachable.
5. A Secrets Manager secret ARN was present and active.
6. The EC2 role successfully retrieved the RDS master credentials from Secrets Manager.
7. PostgreSQL authentication succeeded as the RDS administrator.
8. A `SELECT 1` query completed successfully.
9. A NAT Gateway was available and the private route table had an active `0.0.0.0/0` route to it.

The database password was never written to Terraform configuration or displayed in validation output.

## Operational commands

Check RDS:

```powershell
aws rds describe-db-instances `
  --db-instance-identifier production-multicloud-production-postgres `
  --region eu-north-1 `
  --query "DBInstances[0].{Status:DBInstanceStatus,Endpoint:Endpoint.Address,Port:Endpoint.Port,Public:PubliclyAccessible}"
```

Check CloudWatch alarms:

```powershell
aws cloudwatch describe-alarms `
  --alarm-name-prefix production-multicloud-production-postgres `
  --region eu-north-1 `
  --query "MetricAlarms[].{Name:AlarmName,State:StateValue,Metric:MetricName}"
```

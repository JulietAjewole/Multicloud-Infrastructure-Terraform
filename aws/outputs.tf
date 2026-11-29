data "aws_region" "current" {}

data "aws_caller_identity" "current" {}

output "aws_region" {
  description = "AWS region used by this configuration."
  value       = data.aws_region.current.region
}

output "aws_account_id" {
  description = "AWS account ID used by this configuration."
  value       = data.aws_caller_identity.current.account_id
}

output "vpc_id" {
  description = "ID of the VPC."
  value       = aws_vpc.main.id
}

output "internet_gateway_id" {
  description = "ID of the Internet Gateway attached to the VPC."
  value       = aws_internet_gateway.main.id
}

output "public_subnet_id" {
  description = "ID of the first public subnet."
  value       = aws_subnet.public[0].id
}

output "public_subnet_ids" {
  description = "IDs of all public subnets."
  value       = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  description = "IDs of all private subnets."
  value       = aws_subnet.private[*].id
}

output "public_route_table_id" {
  description = "ID of the public route table."
  value       = aws_route_table.public.id
}

output "private_route_table_id" {
  description = "ID of the private route table."
  value       = aws_route_table.private.id
}

output "web_security_group_id" {
  description = "ID of the public web security group."
  value       = aws_security_group.web.id
}

output "app_security_group_id" {
  description = "ID of the application security group."
  value       = aws_security_group.app.id
}

output "database_security_group_id" {
  description = "ID of the database security group."
  value       = aws_security_group.database.id
}

output "ssm_endpoint_security_group_id" {
  description = "ID of the security group used by Systems Manager VPC endpoints."
  value       = aws_security_group.ssm_endpoints.id
}

output "ssm_vpc_endpoint_ids" {
  description = "IDs of the Systems Manager interface VPC endpoints."
  value       = { for service, endpoint in aws_vpc_endpoint.ssm : service => endpoint.id }
}

output "app_instance_id" {
  description = "ID of the private application EC2 instance."
  value       = aws_instance.app.id
}

output "app_instance_private_ip" {
  description = "Private IPv4 address of the application EC2 instance."
  value       = aws_instance.app.private_ip
}

output "app_autoscaling_group_name" {
  description = "Name of the green application Auto Scaling Group."
  value       = aws_autoscaling_group.app.name
}

output "https_site_url" {
  description = "Public HTTPS URL for the application through CloudFront."
  value       = "https://${aws_cloudfront_distribution.app.domain_name}"
}
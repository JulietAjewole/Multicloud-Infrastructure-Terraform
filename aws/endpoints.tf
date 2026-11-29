locals {
  ssm_interface_endpoint_services = toset([
    "ssm",
    "ssmmessages",
  ])

  secrets_interface_endpoint_services = toset([
    "secretsmanager",
  ])
}

resource "aws_vpc_endpoint" "ssm" {
  for_each = local.ssm_interface_endpoint_services

  vpc_id              = aws_vpc.main.id
  service_name        = "com.amazonaws.${var.aws_region}.${each.value}"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.private[*].id
  security_group_ids  = [aws_security_group.ssm_endpoints.id]
  private_dns_enabled = true

  tags = {
    Name        = "${var.project_name}-${var.environment}-${each.value}"
    Environment = var.environment
    Project     = var.project_name
    Service     = each.value
  }
}

resource "aws_vpc_endpoint" "secretsmanager" {
  for_each = local.secrets_interface_endpoint_services

  vpc_id              = aws_vpc.main.id
  service_name        = "com.amazonaws.${var.aws_region}.${each.value}"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.private[*].id
  security_group_ids  = [aws_security_group.ssm_endpoints.id]
  private_dns_enabled = true

  tags = {
    Name        = "${var.project_name}-${var.environment}-${each.value}"
    Environment = var.environment
    Project     = var.project_name
    Service     = each.value
  }
}

resource "aws_vpc_endpoint" "s3" {
  vpc_id       = aws_vpc.main.id
  service_name = "com.amazonaws.${var.aws_region}.s3"

  route_table_ids = [
    aws_route_table.private.id,
  ]

  tags = {
    Name        = "${var.project_name}-${var.environment}-s3"
    Environment = var.environment
    Project     = var.project_name
  }
}

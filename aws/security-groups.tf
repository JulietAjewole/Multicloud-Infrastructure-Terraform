resource "aws_security_group" "web" {
  name        = "${var.project_name}-${var.environment}-web"
  description = "Public web tier; accepts HTTP and HTTPS."
  vpc_id      = aws_vpc.main.id

  egress {
    description     = "Application traffic to the app tier."
    from_port       = var.app_port
    to_port         = var.app_port
    protocol        = "tcp"
    security_groups = [aws_security_group.app.id]
  }

  tags = {
    Name        = "${var.project_name}-${var.environment}-web"
    Environment = var.environment
    Tier        = "web"
  }
}

resource "aws_security_group" "app" {
  name        = "${var.project_name}-${var.environment}-app"
  description = "Application tier; accepts traffic only from the web tier."
  vpc_id      = aws_vpc.main.id

  egress {
    description = "HTTPS access to package repositories through the NAT gateway."
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "HTTP access to package repositories through the NAT gateway."
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description     = "PostgreSQL traffic to the database tier."
    from_port       = var.database_port
    to_port         = var.database_port
    protocol        = "tcp"
    security_groups = [aws_security_group.database.id]
  }

  egress {
    description     = "HTTPS traffic to Systems Manager interface endpoints."
    from_port       = 443
    to_port         = 443
    protocol        = "tcp"
    security_groups = [aws_security_group.ssm_endpoints.id]
  }

  tags = {
    Name        = "${var.project_name}-${var.environment}-app"
    Environment = var.environment
    Tier        = "app"
  }
}

resource "aws_security_group" "database" {
  name        = "${var.project_name}-${var.environment}-database"
  description = "PostgreSQL tier; accepts traffic only from the application tier."
  vpc_id      = aws_vpc.main.id
  egress      = []

  tags = {
    Name        = "${var.project_name}-${var.environment}-database"
    Environment = var.environment
    Tier        = "database"
  }
}

resource "aws_vpc_security_group_ingress_rule" "web_http" {
  for_each = toset(var.web_ingress_cidrs)

  security_group_id = aws_security_group.web.id
  cidr_ipv4         = each.value
  from_port         = 80
  to_port           = 80
  ip_protocol       = "tcp"
  description       = "HTTP from approved IPv4 ranges."
}

data "aws_ec2_managed_prefix_list" "cloudfront_origin_facing" {
  name = "com.amazonaws.global.cloudfront.origin-facing"
}

resource "aws_vpc_security_group_ingress_rule" "web_from_cloudfront" {
  security_group_id = aws_security_group.web.id
  prefix_list_id    = data.aws_ec2_managed_prefix_list.cloudfront_origin_facing.id
  from_port         = 80
  to_port           = 80
  ip_protocol       = "tcp"
  description       = "HTTP origin traffic from CloudFront."
}

resource "aws_vpc_security_group_ingress_rule" "app_from_web" {
  security_group_id            = aws_security_group.app.id
  referenced_security_group_id = aws_security_group.web.id
  from_port                    = var.app_port
  to_port                      = var.app_port
  ip_protocol                  = "tcp"
  description                  = "Application traffic from web tier only."
}

resource "aws_vpc_security_group_ingress_rule" "database_from_app" {
  security_group_id            = aws_security_group.database.id
  referenced_security_group_id = aws_security_group.app.id
  from_port                    = var.database_port
  to_port                      = var.database_port
  ip_protocol                  = "tcp"
  description                  = "PostgreSQL traffic from application tier only."
}

resource "aws_security_group" "ssm_endpoints" {
  name        = "${var.project_name}-${var.environment}-ssm-endpoints"
  description = "HTTPS ingress from managed EC2 instances to Systems Manager endpoints."
  vpc_id      = aws_vpc.main.id
  egress      = []

  tags = {
    Name        = "${var.project_name}-${var.environment}-ssm-endpoints"
    Environment = var.environment
    Tier        = "management"
  }
}

resource "aws_vpc_security_group_ingress_rule" "ssm_endpoints_from_app" {
  security_group_id            = aws_security_group.ssm_endpoints.id
  referenced_security_group_id = aws_security_group.app.id
  from_port                    = 443
  to_port                      = 443
  ip_protocol                  = "tcp"
  description                  = "HTTPS from managed application instances."
}

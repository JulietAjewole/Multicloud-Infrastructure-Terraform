locals {
  app_database_username = substr(
    replace(lower("${var.project_name}_${var.environment}_app"), "-", "_"),
    0,
    63
  )
}

resource "aws_secretsmanager_secret" "app_database" {
  name                    = "${var.project_name}-${var.environment}-app-database"
  description             = "Least-privilege PostgreSQL credentials for the application runtime."
  recovery_window_in_days = 30

  tags = {
    Name        = "${var.project_name}-${var.environment}-app-database"
    Environment = var.environment
    Project     = var.project_name
    Purpose     = "application-database"
  }
}

resource "aws_security_group" "database_provisioner" {
  name        = "${var.project_name}-${var.environment}-db-provisioner"
  description = "Network access for one-time database principal provisioning."
  vpc_id      = aws_vpc.main.id

  egress {
    description     = "PostgreSQL access to the database."
    from_port       = var.database_port
    to_port         = var.database_port
    protocol        = "tcp"
    security_groups = [aws_security_group.database.id]
  }

  egress {
    description = "HTTPS access to Secrets Manager and CloudWatch Logs."
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name        = "${var.project_name}-${var.environment}-db-provisioner"
    Environment = var.environment
    Project     = var.project_name
    Tier        = "management"
  }
}

resource "aws_vpc_security_group_ingress_rule" "database_from_provisioner" {
  security_group_id            = aws_security_group.database.id
  referenced_security_group_id = aws_security_group.database_provisioner.id
  from_port                    = var.database_port
  to_port                      = var.database_port
  ip_protocol                  = "tcp"
  description                  = "PostgreSQL access from the database-principal provisioner."
}

resource "aws_vpc_security_group_ingress_rule" "ssm_endpoints_from_provisioner" {
  security_group_id            = aws_security_group.ssm_endpoints.id
  referenced_security_group_id = aws_security_group.database_provisioner.id
  from_port                    = 443
  to_port                      = 443
  ip_protocol                  = "tcp"
  description                  = "HTTPS access from the database-principal provisioner."
}

data "aws_iam_policy_document" "database_provisioner_assume_role" {
  statement {
    sid     = "LambdaAssumeRole"
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "database_provisioner" {
  name               = "${var.project_name}-${var.environment}-db-provisioner"
  description        = "One-time Lambda role for creating the least-privilege application database principal."
  assume_role_policy = data.aws_iam_policy_document.database_provisioner_assume_role.json

  tags = {
    Name        = "${var.project_name}-${var.environment}-db-provisioner"
    Environment = var.environment
    Project     = var.project_name
  }
}

resource "aws_cloudwatch_log_group" "database_provisioner" {
  name              = "/aws/lambda/${var.project_name}-${var.environment}-db-provisioner"
  retention_in_days = 30

  tags = {
    Name        = "${var.project_name}-${var.environment}-db-provisioner"
    Environment = var.environment
    Project     = var.project_name
  }
}

resource "aws_iam_role_policy" "database_provisioner" {
  name = "${var.project_name}-${var.environment}-db-provisioner"
  role = aws_iam_role.database_provisioner.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "WriteFunctionLogs"
        Effect   = "Allow"
        Action   = ["logs:CreateLogStream", "logs:PutLogEvents"]
        Resource = "${aws_cloudwatch_log_group.database_provisioner.arn}:*"
      },
      {
        Sid      = "ReadRdsMasterSecret"
        Effect   = "Allow"
        Action   = ["secretsmanager:GetSecretValue"]
        Resource = aws_db_instance.app.master_user_secret[0].secret_arn
      },
      {
        Sid      = "ManageApplicationDatabaseSecret"
        Effect   = "Allow"
        Action   = ["secretsmanager:GetSecretValue", "secretsmanager:PutSecretValue"]
        Resource = aws_secretsmanager_secret.app_database.arn
      },
    ]
  })
}

resource "aws_iam_role_policy_attachment" "database_provisioner_vpc" {
  role       = aws_iam_role.database_provisioner.name
  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/service-role/AWSLambdaVPCAccessExecutionRole"
}

resource "aws_lambda_function" "database_provisioner" {
  filename         = "${path.module}/app/db_provisioner/function.zip"
  source_code_hash = filebase64sha256("${path.module}/app/db_provisioner/function.zip")
  function_name    = "${var.project_name}-${var.environment}-db-provisioner"
  description      = "Creates or reconciles the application PostgreSQL role and its Secrets Manager credential."
  role             = aws_iam_role.database_provisioner.arn
  handler          = "handler.lambda_handler"
  runtime          = "python3.12"
  architectures    = ["x86_64"]
  memory_size      = 256
  timeout          = 60

  vpc_config {
    subnet_ids         = aws_subnet.private[*].id
    security_group_ids = [aws_security_group.database_provisioner.id]
  }

  depends_on = [
    aws_iam_role_policy.database_provisioner,
    aws_iam_role_policy_attachment.database_provisioner_vpc,
    aws_cloudwatch_log_group.database_provisioner,
  ]

  tags = {
    Name        = "${var.project_name}-${var.environment}-db-provisioner"
    Environment = var.environment
    Project     = var.project_name
  }
}

resource "aws_lambda_invocation" "app_database_principal" {
  function_name = aws_lambda_function.database_provisioner.function_name
  input = jsonencode({
    database_host          = aws_db_instance.app.address
    database_port          = aws_db_instance.app.port
    database_name          = aws_db_instance.app.db_name
    database_username      = local.app_database_username
    master_secret_arn      = aws_db_instance.app.master_user_secret[0].secret_arn
    application_secret_arn = aws_secretsmanager_secret.app_database.arn
  })

  triggers = {
    function_source_hash = aws_lambda_function.database_provisioner.source_code_hash
    database_host        = aws_db_instance.app.address
  }
}

output "app_database_secret_arn" {
  description = "ARN of the least-privilege application database credential secret."
  value       = aws_secretsmanager_secret.app_database.arn
}

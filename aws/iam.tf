data "aws_partition" "current" {}

data "aws_iam_policy_document" "ec2_assume_role" {
  statement {
    sid     = "EC2AssumeRole"
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "ec2_ssm" {
  name                 = "${var.project_name}-${var.environment}-ec2-ssm"
  description          = "EC2 workload role with Systems Manager management permissions."
  assume_role_policy   = data.aws_iam_policy_document.ec2_assume_role.json
  max_session_duration = 3600

  tags = {
    Name        = "${var.project_name}-${var.environment}-ec2-ssm"
    Environment = var.environment
    Project     = var.project_name
  }
}

resource "aws_iam_role_policy_attachment" "ec2_ssm_managed_instance_core" {
  role       = aws_iam_role.ec2_ssm.name
  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role_policy" "database_secret_read" {
  name = "${var.project_name}-${var.environment}-database-secret-read"
  role = aws_iam_role.ec2_ssm.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "ReadApplicationDatabaseSecret"
        Effect   = "Allow"
        Action   = ["secretsmanager:GetSecretValue"]
        Resource = aws_secretsmanager_secret.app_database.arn
      }
    ]
  })
}

resource "aws_iam_instance_profile" "ec2_ssm" {
  name = "${var.project_name}-${var.environment}-ec2-ssm"
  role = aws_iam_role.ec2_ssm.name

  tags = {
    Name        = "${var.project_name}-${var.environment}-ec2-ssm"
    Environment = var.environment
    Project     = var.project_name
  }
}

output "ec2_ssm_role_arn" {
  description = "ARN of the EC2 role for Systems Manager managed workloads."
  value       = aws_iam_role.ec2_ssm.arn
}

output "ec2_ssm_instance_profile_name" {
  description = "Instance profile name for EC2 Systems Manager managed workloads."
  value       = aws_iam_instance_profile.ec2_ssm.name
}
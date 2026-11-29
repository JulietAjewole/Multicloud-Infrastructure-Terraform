data "aws_iam_policy_document" "vpc_flow_logs_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }
  }
}

data "aws_iam_policy_document" "vpc_flow_logs" {
  statement {
    sid       = "WriteFlowLogStreams"
    effect    = "Allow"
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents", "logs:DescribeLogStreams"]
    resources = ["${aws_cloudwatch_log_group.vpc_flow_logs.arn}:*"]
  }

  statement {
    sid       = "DescribeLogGroups"
    effect    = "Allow"
    actions   = ["logs:DescribeLogGroups"]
    resources = ["*"]
  }
}

resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  #checkov:skip=CKV_AWS_158: CloudWatch Logs uses its AWS-owned encryption key by default; a customer-managed key adds recurring cost that has not been approved.
  #checkov:skip=CKV_AWS_338: 30-day flow-log retention is the approved period and limits storage cost; retain it unless policy requires longer.
  name              = "/aws/vpc/${var.project_name}-${var.environment}/flow-logs"
  retention_in_days = 30

  tags = {
    Name        = "${var.project_name}-${var.environment}-vpc-flow-logs"
    Environment = var.environment
    Project     = var.project_name
  }
}

resource "aws_iam_role" "vpc_flow_logs" {
  name               = substr("${var.project_name}-${var.environment}-vpc-flow-logs", 0, 64)
  assume_role_policy = data.aws_iam_policy_document.vpc_flow_logs_assume_role.json

  tags = {
    Name        = "${var.project_name}-${var.environment}-vpc-flow-logs"
    Environment = var.environment
    Project     = var.project_name
  }
}

resource "aws_iam_role_policy" "vpc_flow_logs" {
  name   = "${var.project_name}-${var.environment}-vpc-flow-logs"
  role   = aws_iam_role.vpc_flow_logs.id
  policy = data.aws_iam_policy_document.vpc_flow_logs.json
}

resource "aws_flow_log" "main" {
  vpc_id                   = aws_vpc.main.id
  traffic_type             = "ALL"
  log_destination_type     = "cloud-watch-logs"
  log_destination          = aws_cloudwatch_log_group.vpc_flow_logs.arn
  iam_role_arn             = aws_iam_role.vpc_flow_logs.arn
  max_aggregation_interval = 60

  depends_on = [aws_iam_role_policy.vpc_flow_logs]

  tags = {
    Name        = "${var.project_name}-${var.environment}-vpc-flow-logs"
    Environment = var.environment
    Project     = var.project_name
  }
}

resource "aws_cloudwatch_log_group" "postgresql" {
  #checkov:skip=CKV_AWS_158: CloudWatch Logs uses its AWS-owned encryption key by default; a customer-managed key adds recurring cost that has not been approved.
  #checkov:skip=CKV_AWS_338: 30-day retention limits sensitive database-log exposure and CloudWatch storage cost; retain this period unless policy requires longer.
  name              = "/aws/rds/instance/${local.database_identifier}/postgresql"
  retention_in_days = 30

  tags = {
    Name        = "${local.database_identifier}-postgresql"
    Environment = var.environment
    Project     = var.project_name
  }
}

resource "aws_cloudwatch_log_group" "upgrade" {
  #checkov:skip=CKV_AWS_158: CloudWatch Logs uses its AWS-owned encryption key by default; a customer-managed key adds recurring cost that has not been approved.
  #checkov:skip=CKV_AWS_338: 30-day retention limits sensitive database-log exposure and CloudWatch storage cost; retain this period unless policy requires longer.
  name              = "/aws/rds/instance/${local.database_identifier}/upgrade"
  retention_in_days = 30

  tags = {
    Name        = "${local.database_identifier}-upgrade"
    Environment = var.environment
    Project     = var.project_name
  }
}

resource "aws_sns_topic" "database_alarms" {
  name              = "${var.project_name}-${var.environment}-database-alarms"
  kms_master_key_id = "alias/aws/sns"

  tags = {
    Name        = "${var.project_name}-${var.environment}-database-alarms"
    Environment = var.environment
    Project     = var.project_name
  }
}

resource "aws_sns_topic_subscription" "database_alarm_email" {
  count = var.database_alarm_email == "" ? 0 : 1

  topic_arn                       = aws_sns_topic.database_alarms.arn
  protocol                        = "email"
  endpoint                        = var.database_alarm_email
  confirmation_timeout_in_minutes = 10
}

resource "aws_cloudwatch_metric_alarm" "database_cpu" {
  alarm_name          = "${local.database_identifier}-cpu-high"
  alarm_description   = "RDS CPU utilization exceeds 80% for 10 minutes."
  namespace           = "AWS/RDS"
  metric_name         = "CPUUtilization"
  statistic           = "Average"
  period              = 300
  evaluation_periods  = 2
  datapoints_to_alarm = 2
  threshold           = 80
  comparison_operator = "GreaterThanOrEqualToThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.database_alarms.arn]
  ok_actions          = [aws_sns_topic.database_alarms.arn]

  dimensions = {
    DBInstanceIdentifier = aws_db_instance.app.identifier
  }

  tags = {
    Environment = var.environment
    Project     = var.project_name
  }
}

resource "aws_cloudwatch_metric_alarm" "database_free_storage" {
  alarm_name          = "${local.database_identifier}-free-storage-low"
  alarm_description   = "RDS free storage has fallen below 2 GiB."
  namespace           = "AWS/RDS"
  metric_name         = "FreeStorageSpace"
  statistic           = "Minimum"
  period              = 300
  evaluation_periods  = 1
  datapoints_to_alarm = 1
  threshold           = 2147483648
  comparison_operator = "LessThanOrEqualToThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.database_alarms.arn]
  ok_actions          = [aws_sns_topic.database_alarms.arn]

  dimensions = {
    DBInstanceIdentifier = aws_db_instance.app.identifier
  }

  tags = {
    Environment = var.environment
    Project     = var.project_name
  }
}

resource "aws_cloudwatch_metric_alarm" "database_connections" {
  alarm_name          = "${local.database_identifier}-connections-high"
  alarm_description   = "RDS database connections have reached 80."
  namespace           = "AWS/RDS"
  metric_name         = "DatabaseConnections"
  statistic           = "Maximum"
  period              = 300
  evaluation_periods  = 2
  datapoints_to_alarm = 2
  threshold           = 80
  comparison_operator = "GreaterThanOrEqualToThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.database_alarms.arn]
  ok_actions          = [aws_sns_topic.database_alarms.arn]

  dimensions = {
    DBInstanceIdentifier = aws_db_instance.app.identifier
  }

  tags = {
    Environment = var.environment
    Project     = var.project_name
  }
}

output "database_alarm_topic_arn" {
  description = "SNS topic ARN for database CloudWatch alarms."
  value       = aws_sns_topic.database_alarms.arn
}

resource "aws_launch_template" "app" {
  name_prefix   = "${var.project_name}-${var.environment}-app-"
  description   = "Launch template for the rolling application Auto Scaling Group."
  image_id      = data.aws_ssm_parameter.amazon_linux_2023_ami.value
  instance_type = var.ec2_instance_type

  vpc_security_group_ids = [aws_security_group.app.id]

  iam_instance_profile {
    name = aws_iam_instance_profile.ec2_ssm.name
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  block_device_mappings {
    device_name = "/dev/xvda"

    ebs {
      encrypted             = true
      volume_type           = "gp3"
      volume_size           = var.ec2_root_volume_size
      delete_on_termination = true
    }
  }

  user_data = base64encode(templatefile("${path.module}/app/bootstrap.sh.tftpl", {
    application_gzip_b64  = base64gzip(file("${path.module}/app/application.py"))
    app_js_gzip_b64       = base64gzip(file("${path.module}/app/static/app.js"))
    app_port              = var.app_port
    aws_region            = var.aws_region
    creator_photo_bucket  = aws_s3_bucket.app_assets.id
    creator_photo_key     = aws_s3_object.creator_photo.key
    creator_photo_path    = "/opt/production-multicloud-app/static/ajewole-juliet-modupe.jpg"
    database_host         = aws_db_instance.app.address
    database_name         = aws_db_instance.app.db_name
    database_port         = aws_db_instance.app.port
    database_secret_arn   = aws_secretsmanager_secret.app_database.arn
    index_gzip_b64        = base64gzip(file("${path.module}/app/static/index.html"))
    requirements_gzip_b64 = base64gzip(file("${path.module}/app/requirements.txt"))
    styles_gzip_b64       = base64gzip(file("${path.module}/app/static/styles.css"))
  }))

  update_default_version = true

  tag_specifications {
    resource_type = "instance"

    tags = {
      Name        = "${var.project_name}-${var.environment}-app"
      Environment = var.environment
      Project     = var.project_name
      Tier        = "app"
    }
  }

  tags = {
    Name        = "${var.project_name}-${var.environment}-app"
    Environment = var.environment
    Project     = var.project_name
    Tier        = "app"
  }
}

resource "aws_autoscaling_group" "app" {
  name                      = "${var.project_name}-${var.environment}-app"
  min_size                  = 1
  desired_capacity          = 1
  max_size                  = 2
  health_check_type         = "ELB"
  health_check_grace_period = 300
  default_instance_warmup   = 180
  vpc_zone_identifier       = aws_subnet.private[*].id
  target_group_arns         = [aws_lb_target_group.app_green.arn]
  wait_for_capacity_timeout = "15m"

  launch_template {
    id      = aws_launch_template.app.id
    version = aws_launch_template.app.latest_version
  }

  instance_refresh {
    strategy = "Rolling"

    preferences {
      min_healthy_percentage = 100
      max_healthy_percentage = 200
      instance_warmup        = 180
      skip_matching          = true
      auto_rollback          = true
    }
  }

  tag {
    key                 = "Name"
    value               = "${var.project_name}-${var.environment}-app"
    propagate_at_launch = true
  }

  tag {
    key                 = "Environment"
    value               = var.environment
    propagate_at_launch = true
  }

  tag {
    key                 = "Project"
    value               = var.project_name
    propagate_at_launch = true
  }

  tag {
    key                 = "Tier"
    value               = "app"
    propagate_at_launch = true
  }

  depends_on = [
    aws_lambda_invocation.app_database_principal,
    aws_lb_listener_rule.green_validation,
    aws_iam_role_policy.app_creator_photo_read,
    aws_iam_role_policy.database_secret_read,
    aws_iam_role_policy_attachment.ec2_ssm_managed_instance_core,
    aws_s3_object.creator_photo,
  ]
}

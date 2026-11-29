locals {
  alb_name              = "${substr(var.project_name, 0, 15)}-${substr(var.environment, 0, 8)}-alb"
  app_target_name       = "${substr(var.project_name, 0, 15)}-${substr(var.environment, 0, 8)}-app"
  green_app_target_name = "${substr(var.project_name, 0, 12)}-${substr(var.environment, 0, 7)}-green"
  active_app_target_arn = var.active_app_color == "green" ? aws_lb_target_group.app_green.arn : aws_lb_target_group.app.arn
}

resource "aws_lb" "app" {
  #checkov:skip=CKV_AWS_91: Access logs are deferred pending S3 storage cost, retention requirements, and review of client IP/request data handling.
  #checkov:skip=CKV2_AWS_28: WAF is deferred pending cost and operational review; the internet-facing ALB currently has no WAF.
  #checkov:skip=CKV2_AWS_20: Viewer HTTP is redirected to HTTPS by CloudFront; the ALB remains an HTTP origin because no custom domain certificate is configured.
  name               = local.alb_name
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.web.id]
  subnets            = aws_subnet.public[*].id

  enable_deletion_protection = var.environment == "production"
  drop_invalid_header_fields = true

  tags = {
    Name        = "${var.project_name}-${var.environment}-alb"
    Environment = var.environment
    Project     = var.project_name
  }
}

resource "aws_lb_target_group" "app" {
  #checkov:skip=CKV_AWS_378: HTTP is retained on the private ALB-to-EC2 hop; the instance is private and its application port accepts traffic only from the ALB security group.
  name        = local.app_target_name
  port        = var.app_port
  protocol    = "HTTP"
  target_type = "instance"
  vpc_id      = aws_vpc.main.id

  health_check {
    enabled             = true
    protocol            = "HTTP"
    path                = "/health"
    matcher             = "200-399"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 3
    unhealthy_threshold = 3
  }

  tags = {
    Name        = "${var.project_name}-${var.environment}-app"
    Environment = var.environment
    Project     = var.project_name
  }
}

resource "aws_lb_target_group" "app_green" {
  #checkov:skip=CKV_AWS_378: HTTP is retained on the private ALB-to-EC2 hop; the instance is private and its application port accepts traffic only from the ALB security group.
  name        = local.green_app_target_name
  port        = var.app_port
  protocol    = "HTTP"
  target_type = "instance"
  vpc_id      = aws_vpc.main.id

  health_check {
    enabled             = true
    protocol            = "HTTP"
    path                = "/health"
    matcher             = "200-399"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 3
    unhealthy_threshold = 3
  }

  tags = {
    Name        = "${var.project_name}-${var.environment}-green"
    Environment = var.environment
    Project     = var.project_name
  }
}

resource "aws_lb_target_group_attachment" "app" {
  target_group_arn = aws_lb_target_group.app.arn
  target_id        = aws_instance.app.id
  port             = var.app_port
}

resource "aws_lb_listener" "http" {
  #checkov:skip=CKV_AWS_2: Viewer TLS terminates at CloudFront with its default certificate; the ALB remains an HTTP origin because no custom domain certificate is configured.
  #checkov:skip=CKV_AWS_103: Viewer TLS terminates at CloudFront with its default certificate; the ALB remains an HTTP origin because no custom domain certificate is configured.
  load_balancer_arn = aws_lb.app.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = local.active_app_target_arn
  }
}

resource "aws_lb_listener_rule" "green_validation" {
  listener_arn = aws_lb_listener.http.arn
  priority     = 100

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app_green.arn
  }

  condition {
    http_header {
      http_header_name = "X-Preview-Color"
      values           = ["green"]
    }
  }
}

output "alb_dns_name" {
  description = "DNS name of the public application load balancer."
  value       = aws_lb.app.dns_name
}

output "alb_zone_id" {
  description = "Route 53 hosted zone ID associated with the load balancer."
  value       = aws_lb.app.zone_id
}

output "target_group_arn" {
  description = "ARN of the application load balancer target group."
  value       = aws_lb_target_group.app.arn
}

output "green_target_group_arn" {
  description = "ARN of the green application target group used for staged deployment."
  value       = aws_lb_target_group.app_green.arn
}
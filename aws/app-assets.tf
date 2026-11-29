locals {
  app_assets_bucket_name = "${var.project_name}-${var.environment}-${data.aws_caller_identity.current.account_id}-app-assets"
  creator_photo_key      = "creator/ajewole-juliet-modupe.jpg"
  creator_photo_path     = "${path.module}/app/static/ajewole-juliet-modupe.jpg"
  app_diagram_files = {
    "aws-platform-architecture.svg"    = "${path.module}/app/static/aws-platform-architecture.svg"
    "identity-and-data-boundaries.svg" = "${path.module}/app/static/identity-and-data-boundaries.svg"
    "green-release-flow.svg"           = "${path.module}/app/static/green-release-flow.svg"
  }
}

resource "aws_s3_bucket" "app_assets" {
  bucket = local.app_assets_bucket_name

  tags = {
    Name        = "${var.project_name}-${var.environment}-app-assets"
    Environment = var.environment
    Project     = var.project_name
  }
}

resource "aws_s3_bucket_public_access_block" "app_assets" {
  bucket = aws_s3_bucket.app_assets.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "app_assets" {
  bucket = aws_s3_bucket.app_assets.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_object" "creator_photo" {
  bucket                 = aws_s3_bucket.app_assets.id
  key                    = local.creator_photo_key
  source                 = local.creator_photo_path
  source_hash            = filemd5(local.creator_photo_path)
  content_type           = "image/jpeg"
  server_side_encryption = "AES256"
}

resource "aws_s3_object" "app_diagram" {
  for_each = local.app_diagram_files

  bucket                 = aws_s3_bucket.app_assets.id
  key                    = "diagrams/${each.key}"
  source                 = each.value
  source_hash            = filemd5(each.value)
  content_type           = "image/svg+xml"
  server_side_encryption = "AES256"
}

resource "aws_iam_role_policy" "app_creator_photo_read" {
  name = "${var.project_name}-${var.environment}-creator-photo-read"
  role = aws_iam_role.ec2_ssm.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "ReadApplicationAssets"
        Effect = "Allow"
        Action = ["s3:GetObject"]
        Resource = concat(
          [aws_s3_object.creator_photo.arn],
          [for diagram in values(aws_s3_object.app_diagram) : diagram.arn],
        )
      }
    ]
  })
}

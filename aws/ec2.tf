data "aws_ssm_parameter" "amazon_linux_2023_ami" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

resource "aws_instance" "app" {
  #checkov:skip=CKV_AWS_126: One-minute EC2 metrics add CloudWatch cost and are not required for the current monitoring needs.
  #checkov:skip=CKV_AWS_135: EBS optimization is deferred until a reviewed maintenance window because changing the live instance attribute may require stopping the instance.
  ami                         = data.aws_ssm_parameter.amazon_linux_2023_ami.value
  instance_type               = var.ec2_instance_type
  subnet_id                   = aws_subnet.private[0].id
  vpc_security_group_ids      = [aws_security_group.app.id]
  iam_instance_profile        = aws_iam_instance_profile.ec2_ssm.name
  associate_public_ip_address = false
  user_data                   = <<-USERDATA
    #!/bin/bash
    set -euo pipefail

    cat > /opt/production-multicloud-app.py <<'PYTHON'
    from http.server import BaseHTTPRequestHandler, HTTPServer

    class Handler(BaseHTTPRequestHandler):
        def do_GET(self):
            if self.path == "/health":
                body = b"ok\n"
                self.send_response(200)
            else:
                body = b"Production Multicloud demo application\n"
                self.send_response(200)

            self.send_header("Content-Type", "text/plain; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

    HTTPServer(("0.0.0.0", ${var.app_port}), Handler).serve_forever()
    PYTHON

    chmod 0644 /opt/production-multicloud-app.py

    cat > /etc/systemd/system/production-multicloud-app.service <<'UNIT'
    [Unit]
    Description=Production Multicloud demo application
    After=network.target

    [Service]
    Type=simple
    User=nobody
    Group=nobody
    ExecStart=/usr/bin/python3 -u /opt/production-multicloud-app.py
    Restart=on-failure
    RestartSec=5
    NoNewPrivileges=true
    ProtectSystem=strict
    ProtectHome=true
    PrivateTmp=true

    [Install]
    WantedBy=multi-user.target
    UNIT

    systemctl daemon-reload
    systemctl enable --now production-multicloud-app.service
  USERDATA

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    encrypted             = true
    volume_type           = "gp3"
    volume_size           = var.ec2_root_volume_size
    delete_on_termination = true
  }

  tags = {
    Name        = "${var.project_name}-${var.environment}-app"
    Environment = var.environment
    Project     = var.project_name
    Tier        = "app"
  }

  depends_on = [
    aws_iam_role_policy_attachment.ec2_ssm_managed_instance_core,
  ]
}
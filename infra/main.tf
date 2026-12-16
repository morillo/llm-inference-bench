data "aws_ssm_parameter" "dlami" {
  name = "/aws/service/deeplearning/ami/x86_64/base-oss-nvidia-driver-gpu-ubuntu-24.04/latest/ami-id"
}

data "aws_vpc" "default" {
  default = true
}

data "aws_subnet" "default" {
  vpc_id            = data.aws_vpc.default.id
  availability_zone = var.az
  default_for_az    = true
}

resource "aws_key_pair" "bench" {
  key_name   = "${var.project}-key"
  public_key = file("${path.module}/keys/llm-bench.pub")
}

resource "aws_security_group" "bench" {
  name        = "${var.project}-sg"
  description = "SSH from one IP; all egress"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.my_ip]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_instance" "bench" {
  ami                                  = data.aws_ssm_parameter.dlami.value
  instance_type                        = var.instance_type
  subnet_id                            = data.aws_subnet.default.id
  key_name                             = aws_key_pair.bench.key_name
  vpc_security_group_ids               = [aws_security_group.bench.id]
  instance_initiated_shutdown_behavior = "stop"
  user_data                            = file("${path.module}/user_data.yaml")

  dynamic "instance_market_options" {
    for_each = var.use_spot ? [1] : []
    content {
      market_type = "spot"
      spot_options {
        spot_instance_type             = "persistent"
        instance_interruption_behavior = "stop"
      }
    }
  }

  root_block_device {
    volume_size           = var.root_gb
    volume_type           = "gp3"
    delete_on_termination = true
  }

  metadata_options {
    http_tokens = "required"
  }

  tags = {
    Name    = var.project
    Project = var.project
  }

  lifecycle {
    # A new DLAMI release must not replace the instance (and its disk).
    ignore_changes = [ami]
  }
}

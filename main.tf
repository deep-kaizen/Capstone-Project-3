provider "aws" {
  region = var.region
}

# Get latest Amazon Linux 2 AMI
data "aws_ssm_parameter" "al2" {
  name = "/aws/service/ami-amazon-linux-latest/amzn2-ami-hvm-x86_64-gp2"
}

# Security Group

data "aws_vpc" "selected" {
  filter {
    name   = "tag:Name"
    values = ["sur-vpc"]
  }
}

resource "aws_security_group" "ec2_sg" {
  name   = "cpu-test-sg"
  vpc_id = data.aws_vpc.selected.id

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "cpu-test-sg"
  }
}

data "aws_subnets" "selected" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.selected.id]
  }
}


# EC2 Instance
resource "aws_instance" "cpu_test" {
  ami           = data.aws_ssm_parameter.al2.value
  instance_type = var.instance_type
  key_name      = var.key_name

  subnet_id = data.aws_subnets.selected.ids[0]

  security_groups = [aws_security_group.ec2_sg.id]
  
  user_data = <<-EOF
            #!/bin/bash
            end=$((SECONDS+300))
            while [ $SECONDS -lt $end ]; do :; done
            EOF

  tags = {
    Name = "cpu-monitor-instance-sur"
  }
}

# CloudWatch Alarm
resource "aws_cloudwatch_metric_alarm" "cpu_alarm" {
  alarm_name          = "High-CPU-Utilization"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = 60
  statistic           = "Average"
  threshold           = 70
  alarm_description   = "Alarm when CPU exceeds 70%"
  dimensions = {
    InstanceId = aws_instance.cpu_test.id
  }
}


resource "aws_security_group" "instance_sg" {
  name        = "advik-instance-sg"
  description = "Security group for test instances"
  vpc_id      = aws_vpc.main.id

  ingress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [var.vpc_cidr]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "advik-instance-sg"
  }
}

# Router Instances (Custom NAT) - Using aws_instance with spot options for better attribute control
resource "aws_instance" "routers" {
  count = var.instance_count

  ami                    = data.aws_ami.amazon_linux_2_x86.id
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.public[count.index].id
  vpc_security_group_ids = [aws_security_group.instance_sg.id]
  iam_instance_profile   = aws_iam_instance_profile.ssm_profile.name
  source_dest_check      = false # Strictly enforced on the instance resource

  instance_market_options {
    market_type = "spot"
    spot_options {
      spot_instance_type             = "persistent"
      instance_interruption_behavior = "stop"
    }
  }

  user_data = <<-EOF
    #!/bin/bash
    hostnamectl set-hostname ${local.machine_labels[count.index]}-router

    # Enable IP forwarding
    sysctl -w net.ipv4.ip_forward=1
    echo "net.ipv4.ip_forward=1" >> /etc/sysctl.conf

    # Explicitly set FORWARD policy to ACCEPT
    iptables -P FORWARD ACCEPT
    iptables -F FORWARD

    # NAT Masquerade for traffic leaving the VPC
    iptables -t nat -F
    iptables -t nat -A POSTROUTING -o eth0 -s ${var.vpc_cidr} ! -d ${var.vpc_cidr} -j MASQUERADE

    # TCP MSS Clamping
    iptables -t mangle -A FORWARD -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --clamp-mss-to-pmtu

    # Make rules persistent
    yum install -y iptables-services
    systemctl enable iptables
    service iptables save
  EOF

  tags = {
    Name = "${local.machine_labels[count.index]}-router"
  }
}

# Worker Instances
resource "aws_instance" "test_instances" {
  count = var.instance_count

  ami                    = data.aws_ami.amazon_linux_2_x86.id
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.private[count.index].id
  vpc_security_group_ids = [aws_security_group.instance_sg.id]
  iam_instance_profile   = aws_iam_instance_profile.ssm_profile.name

  instance_market_options {
    market_type = "spot"
    spot_options {
      spot_instance_type             = "persistent"
      instance_interruption_behavior = "stop"
    }
  }

  user_data = <<-EOF
    #!/bin/bash
    hostnamectl set-hostname ${local.machine_labels[count.index]}

    # Install Go 1.22.5
    wget https://go.dev/dl/go1.22.5.linux-amd64.tar.gz
    rm -rf /usr/local/go
    tar -C /usr/local -xzf go1.22.5.linux-amd64.tar.gz

    # Setup env
    mkdir -p /home/ssm-user
    echo 'export PATH=$PATH:/usr/local/go/bin' >> /home/ssm-user/.bashrc
    echo 'export PATH=$PATH:/usr/local/go/bin' >> /root/.bashrc

    /usr/local/go/bin/go version
  EOF

  tags = {
    Name = "${local.machine_labels[count.index]}"
  }
}

# Routing for Workers via their specific Routers
resource "aws_route_table" "private_worker" {
  count  = var.instance_count
  vpc_id = aws_vpc.main.id

  route {
    cidr_block           = "0.0.0.0/0"
    network_interface_id = aws_instance.routers[count.index].primary_network_interface_id
  }

  tags = {
    Name = "${local.machine_labels[count.index]}-rt"
  }
}

resource "aws_route_table_association" "private_worker" {
  count          = var.instance_count
  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private_worker[count.index].id
}

# IAM Role for EC2 SSM Access
resource "aws_iam_role" "ssm_role" {
  name = "advik-ssm-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "ssm_policy" {
  role       = aws_iam_role.ssm_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "ssm_profile" {
  name = "advik-ssm-instance-profile"
  role = aws_iam_role.ssm_role.name
}

# IAM Role for Scheduler
resource "aws_iam_role" "scheduler_role" {
  name = "advik-scheduler-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "scheduler.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_iam_role_policy" "scheduler_policy" {
  name = "advik-scheduler-policy"
  role = aws_iam_role.scheduler_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "ec2:StartInstances",
          "ec2:StopInstances"
        ]
        Effect   = "Allow"
        Resource = "*"
      }
    ]
  })
}

# Start Schedule: Mon-Fri 9am
resource "aws_scheduler_schedule" "start_instances" {
  name       = "advik-start-instances"
  group_name = "default"

  flexible_time_window {
    mode = "OFF"
  }

  schedule_expression = "cron(0 9 ? * MON-FRI *)"

  target {
    arn      = "arn:aws:scheduler:::aws-sdk:ec2:startInstances"
    role_arn = aws_iam_role.scheduler_role.arn

    input = jsonencode({
      InstanceIds = concat(
        aws_instance.test_instances[*].id,
        aws_instance.routers[*].id
      )
    })
  }
}

# Stop Schedule: Mon-Fri 9pm
resource "aws_scheduler_schedule" "stop_instances" {
  name       = "advik-stop-instances"
  group_name = "default"

  flexible_time_window {
    mode = "OFF"
  }

  schedule_expression = "cron(0 21 ? * MON-FRI *)"

  target {
    arn      = "arn:aws:scheduler:::aws-sdk:ec2:stopInstances"
    role_arn = aws_iam_role.scheduler_role.arn

    input = jsonencode({
      InstanceIds = concat(
        aws_instance.test_instances[*].id,
        aws_instance.routers[*].id
      )
    })
  }
}

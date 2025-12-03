# -------------------------------
# VPC
# -------------------------------
resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"
}

# -------------------------------
# INTERNET GATEWAY
# -------------------------------
resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.main.id
}

# -------------------------------
# PUBLIC SUBNETS
# -------------------------------
resource "aws_subnet" "public_1" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "ap-south-2a"
  map_public_ip_on_launch = true
}

resource "aws_subnet" "public_2" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.2.0/24"
  availability_zone       = "ap-south-2b"
  map_public_ip_on_launch = true
}

# -------------------------------
# ROUTE TABLE + ASSOCIATION
# -------------------------------
resource "aws_route_table" "public_rt" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }
}

resource "aws_route_table_association" "a" {
  subnet_id      = aws_subnet.public_1.id
  route_table_id = aws_route_table.public_rt.id
}

resource "aws_route_table_association" "b" {
  subnet_id      = aws_subnet.public_2.id
  route_table_id = aws_route_table.public_rt.id
}

# -------------------------------
# SECURITY GROUP
# -------------------------------
resource "aws_security_group" "web_sg" {
  name        = "web-sg"
  description = "Allow HTTP and SSH"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "HTTP"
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
}

# -------------------------------
# USER DATA SCRIPT
# -------------------------------
locals {
  userdata_1 = <<-EOF
  #!/bin/bash
  yum update -y
  yum install -y git nginx
  systemctl start nginx
  systemctl enable nginx
  
  cd /home/ec2-user
  git clone https://github.com/VLingarao/aws-reactjs-frontend.git
  cd aws-reactjs-frontend
  yum install -y nodejs npm
  npm install
  npm run build
  
  rm -rf /usr/share/nginx/html/*
  cp -r dist/* /usr/share/nginx/html/
  systemctl restart nginx
  EOF

  userdata_2 = <<-EOF
  #!/bin/bash
  yum update -y
  yum install -y git nginx
  systemctl start nginx
  systemctl enable nginx

  cd /home/ec2-user
  git clone https://github.com/VLingarao/portfolio-vlingarao.git
  cd portfolio-vlingarao
  yum install -y nodejs npm
  npm install
  npm run build

  rm -rf /usr/share/nginx/html/*
  cp -r dist/* /usr/share/nginx/html/
  systemctl restart nginx
  EOF
}

# -------------------------------
# EC2 INSTANCES
# -------------------------------
resource "aws_instance" "app1" {
  ami           = var.ami_id
  instance_type = var.instance_type
  key_name      = var.key_name

  subnet_id              = aws_subnet.public_1.id
  vpc_security_group_ids = [aws_security_group.web_sg.id]

  user_data = local.userdata_1

  tags = {
    Name = "React-App-1"
  }
}

resource "aws_instance" "app2" {
  ami           = var.ami_id
  instance_type = var.instance_type
  key_name      = var.key_name

  subnet_id              = aws_subnet.public_2.id
  vpc_security_group_ids = [aws_security_group.web_sg.id]

  user_data = local.userdata_2

  tags = {
    Name = "React-App-2"
  }
}

# -------------------------------
# LOAD BALANCER
# -------------------------------
resource "aws_lb" "alb" {
  name               = "react-alb"
  load_balancer_type = "application"
  security_groups    = [aws_security_group.web_sg.id]
  subnets            = [
    aws_subnet.public_1.id,
    aws_subnet.public_2.id
  ]
}

# -------------------------------
# TARGET GROUP
# -------------------------------
resource "aws_lb_target_group" "tg" {
  name     = "react-tg"
  port     = 80
  protocol = "HTTP"
  vpc_id   = aws_vpc.main.id

  health_check {
    path = "/"
    port = "80"
  }
}

resource "aws_lb_target_group_attachment" "tg_app1" {
  target_group_arn = aws_lb_target_group.tg.arn
  target_id        = aws_instance.app1.id
  port             = 80
}

resource "aws_lb_target_group_attachment" "tg_app2" {
  target_group_arn = aws_lb_target_group.tg.arn
  target_id        = aws_instance.app2.id
  port             = 80
}

# -------------------------------
# LISTENER
# -------------------------------
resource "aws_lb_listener" "listener" {
  load_balancer_arn = aws_lb.alb.arn
  port              = "80"
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.tg.arn
  }
}

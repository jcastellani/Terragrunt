resource "aws_security_group" "allow_internal_http" {
  vpc_id = module.vpc.vpc_id
  name   = "AllowInternalHttp"
  egress {
    cidr_blocks = ["0.0.0.0/0"]
    protocol    = "-1"
    from_port   = 0
    to_port     = 0
  }
  ingress {
    cidr_blocks = ["10.0.0.0/8", "172.16.0.0/22"]
    protocol    = "tcp"
    from_port   = 80
    to_port     = 80
  }
  ingress {
    cidr_blocks = ["10.0.0.0/8", "172.16.0.0/22"]
    protocol    = "tcp"
    from_port   = 8080
    to_port     = 8080
  }
  ingress {
    cidr_blocks = ["10.0.0.0/8", "172.16.0.0/22"]
    protocol    = "tcp"
    from_port   = 443
    to_port     = 443
  }
  tags = var.tags
}

resource "aws_security_group" "allow_ping_internal" {
  vpc_id = module.vpc.vpc_id
  name   = "AllowICMPInternal"
  egress {
    cidr_blocks = ["0.0.0.0/0"]
    protocol    = "-1"
    from_port   = 0
    to_port     = 0
  }
  ingress {
    cidr_blocks = ["10.0.0.0/8", "172.16.0.0/22"]
    protocol    = "icmp"
    from_port   = "-1"
    to_port     = "-1"
  }
  tags = var.tags
}

resource "aws_security_group" "allow_ssh_internal" {
  vpc_id = module.vpc.vpc_id
  name   = "AllowSSHInternal"
  egress {
    cidr_blocks = ["0.0.0.0/0"]
    protocol    = "-1"
    from_port   = 0
    to_port     = 0
  }
  ingress {
    cidr_blocks = ["10.0.0.0/8", "172.16.0.0/22"]
    protocol    = "tcp"
    from_port   = "22"
    to_port     = "22"
  }
  tags = var.tags
}

resource "aws_security_group" "allow_ssh_external" {
  vpc_id = module.vpc.vpc_id
  name   = "AllowSSHExternal"
  egress {
    cidr_blocks = ["0.0.0.0/0"]
    protocol    = "-1"
    from_port   = 0
    to_port     = 0
  }
  ingress {
    cidr_blocks = ["0.0.0.0/0"]
    protocol    = "tcp"
    from_port   = "22"
    to_port     = "22"
  }
  tags = var.tags
}

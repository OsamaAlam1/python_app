# ============================================================
# VULNERABLE TERRAFORM - For DevSecOps Practice
# Contains intentional misconfigurations for Checkov/TFSec
# ============================================================

terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
  # VULNERABILITY 1: No remote state backend (state stored locally)
  # VULNERABILITY 2: No state encryption
}

provider "aws" {
  region = var.aws_region

  # VULNERABILITY 3: Hardcoded credentials in provider
  access_key = "AKIAIOSFODNN7EXAMPLE"
  secret_key = "wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY"
}

# ─────────────────────────────────────────────────────────────
# VULNERABILITY 4: S3 Bucket - Public Access Allowed
# ─────────────────────────────────────────────────────────────
resource "aws_s3_bucket" "app_bucket" {
  bucket = "vulnerable-app-bucket-${random_id.bucket_id.hex}"

  # VULNERABILITY: No server-side encryption
  # VULNERABILITY: No access logging
  # VULNERABILITY: No versioning
  tags = {
    Name = "VulnerableAppBucket"
  }
}

resource "random_id" "bucket_id" {
  byte_length = 4
}

# VULNERABILITY 5: Public ACL on S3 bucket
resource "aws_s3_bucket_acl" "app_bucket_acl" {
  bucket = aws_s3_bucket.app_bucket.id
  acl    = "public-read"    # Checkov: CKV_AWS_20
}

# VULNERABILITY 6: No S3 bucket versioning
# VULNERABILITY 7: No S3 bucket logging

# ─────────────────────────────────────────────────────────────
# VULNERABILITY 8: Security Group - Open to World
# ─────────────────────────────────────────────────────────────
resource "aws_security_group" "app_sg" {
  name        = "vulnerable-app-sg"
  description = "Security group for vulnerable app"
  vpc_id      = aws_vpc.main.id

  # VULNERABILITY: SSH open to entire internet
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]    # Checkov: CKV_AWS_24
  }

  # VULNERABILITY: All ports open to internet
  ingress {
    from_port   = 0
    to_port     = 65535
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]    # TFSec: aws-vpc-no-public-ingress-sgr
  }

  # VULNERABILITY: All outbound traffic allowed
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# ─────────────────────────────────────────────────────────────
# VULNERABILITY 9: EC2 Instance - Multiple Issues
# ─────────────────────────────────────────────────────────────
resource "aws_instance" "app_server" {
  ami           = var.ami_id
  instance_type = "t2.micro"
  subnet_id     = aws_subnet.public.id

  # VULNERABILITY: Instance in public subnet
  associate_public_ip_address = true

  # VULNERABILITY: No IAM instance profile with least privilege
  # VULNERABILITY: Using default VPC

  # VULNERABILITY: Metadata service v1 enabled (SSRF risk)
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "optional"   # Should be "required" for IMDSv2
    http_put_response_hop_limit = 2
  }

  # VULNERABILITY: EBS volume not encrypted
  root_block_device {
    volume_type = "gp2"
    volume_size = 20
    encrypted   = false    # Checkov: CKV_AWS_8
  }

  # VULNERABILITY: Hardcoded user data with secrets
  user_data = <<-EOF
    #!/bin/bash
    export DB_PASSWORD="admin123"
    export API_KEY="sk-proj-abc123xyz789secretkey"
    export AWS_SECRET="wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY"
    pip install -r requirements.txt
    python app.py
  EOF

  vpc_security_group_ids = [aws_security_group.app_sg.id]

  # VULNERABILITY: No monitoring enabled
  monitoring = false    # Checkov: CKV_AWS_126

  tags = {
    Name = "VulnerableAppServer"
  }
}

# ─────────────────────────────────────────────────────────────
# VULNERABILITY 10: RDS - Insecure Configuration
# ─────────────────────────────────────────────────────────────
resource "aws_db_instance" "app_db" {
  identifier        = "vulnerable-app-db"
  engine            = "mysql"
  engine_version    = "5.7"
  instance_class    = "db.t3.micro"
  allocated_storage = 20

  # VULNERABILITY: Hardcoded credentials
  db_name  = "appdb"
  username = "admin"
  password = "admin123"    # Checkov: CKV_AWS_17

  # VULNERABILITY: Public database access
  publicly_accessible = true    # Checkov: CKV_AWS_17

  # VULNERABILITY: No encryption at rest
  storage_encrypted = false    # Checkov: CKV_AWS_17

  # VULNERABILITY: No deletion protection
  deletion_protection = false

  # VULNERABILITY: No backup retention
  backup_retention_period = 0    # Checkov: CKV_AWS_133

  # VULNERABILITY: Minor version auto upgrade disabled
  auto_minor_version_upgrade = false

  # VULNERABILITY: No enhanced monitoring
  monitoring_interval = 0

  skip_final_snapshot = true

  tags = {
    Name = "VulnerableDB"
  }
}

# ─────────────────────────────────────────────────────────────
# VULNERABILITY 11: IAM Role - Overly Permissive
# ─────────────────────────────────────────────────────────────
resource "aws_iam_role" "app_role" {
  name = "vulnerable-app-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
    }]
  })
}

# VULNERABILITY: AdministratorAccess policy attached
resource "aws_iam_role_policy_attachment" "admin_policy" {
  role       = aws_iam_role.app_role.name
  policy_arn = "arn:aws:iam::aws:policy/AdministratorAccess"  # Checkov: CKV_AWS_40
}

# ─────────────────────────────────────────────────────────────
# VULNERABILITY 12: VPC - No Flow Logs
# ─────────────────────────────────────────────────────────────
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true
  # VULNERABILITY: No VPC flow logs (Checkov: CKV2_AWS_12)

  tags = { Name = "VulnerableVPC" }
}

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "${var.aws_region}a"
  map_public_ip_on_launch = true    # VULNERABILITY: Auto public IP

  tags = { Name = "PublicSubnet" }
}

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = "VulnerableIGW" }
}

# ─────────────────────────────────────────────────────────────
# VULNERABILITY 13: CloudTrail - Disabled
# ─────────────────────────────────────────────────────────────
resource "aws_cloudtrail" "app_trail" {
  name                          = "vulnerable-trail"
  s3_bucket_name                = aws_s3_bucket.app_bucket.id
  include_global_service_events = false   # Should be true
  is_multi_region_trail         = false   # Should be true (Checkov: CKV_AWS_67)
  enable_log_file_validation    = false   # Should be true (Checkov: CKV_AWS_36)

  # VULNERABILITY: No CloudWatch logs integration
  # VULNERABILITY: No SNS topic for alerts
}

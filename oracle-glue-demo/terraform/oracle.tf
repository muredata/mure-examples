# Source database: Oracle Database 23ai Free on a private EC2 instance. No public IP and no SSH;
# access is through AWS Systems Manager.

locals {
  # Set by the Oracle Free installer.
  oracle_port    = 1521
  oracle_service = "FREEPDB1"
}

# The Oracle package needs a RHEL 8 compatible system, which Amazon Linux isn't.
data "aws_ami" "almalinux8" {
  most_recent = true
  owners      = ["764336703387"] # AlmaLinux OS Foundation

  filter {
    name   = "name"
    values = ["AlmaLinux OS 8*x86_64"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }

  filter {
    name   = "root-device-type"
    values = ["ebs"]
  }
}

resource "aws_iam_role" "oracle" {
  name = "role-${local.basename}-oracle"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "ec2.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "oracle_ssm" {
  role       = aws_iam_role.oracle.name
  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role_policy" "oracle_secrets" {
  name = "read-oracle-secrets"
  role = aws_iam_role.oracle.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = "secretsmanager:GetSecretValue"
      Resource = [
        aws_secretsmanager_secret.oracle_admin.arn,
        aws_secretsmanager_secret.oracle_reader.arn,
      ]
    }]
  })
}

resource "aws_iam_instance_profile" "oracle" {
  name = "profile-${local.basename}-oracle"
  role = aws_iam_role.oracle.name
}

resource "aws_instance" "oracle" {
  ami                    = data.aws_ami.almalinux8.id
  instance_type          = var.oracle_instance_type
  subnet_id              = aws_subnet.private.id
  vpc_security_group_ids = [aws_security_group.oracle.id]
  iam_instance_profile   = aws_iam_instance_profile.oracle.name
  tags                   = { Name = "ec2-${local.basename}-oracle" }

  # Installs Oracle and loads the sample data. Changing the script or the SQL recreates the
  # machine.
  user_data_replace_on_change = true
  user_data = templatefile("${path.module}/scripts/oracle_bootstrap.sh.tftpl", {
    region           = var.region
    service          = local.oracle_service
    port             = local.oracle_port
    admin_secret     = aws_secretsmanager_secret.oracle_admin.name
    reader_secret    = aws_secretsmanager_secret.oracle_reader.name
    password_version = local.oracle_password_version
    schema_sql       = file("${path.module}/../oracle/01_schema.sql")
    data_sql         = file("${path.module}/../oracle/02_data.sql")
    changes_sql      = file("${path.module}/../oracle/03_changes.sql")
  })

  root_block_device {
    volume_size = 50
    volume_type = "gp3"
    encrypted   = true
  }

  metadata_options {
    http_tokens = "required"
  }

  # The bootstrap needs internet access and the secrets from its first minute.
  depends_on = [
    aws_iam_role_policy.oracle_secrets,
    aws_route_table_association.private,
    aws_secretsmanager_secret_version.oracle_admin,
    aws_secretsmanager_secret_version.oracle_reader,
    aws_vpc_security_group_egress_rule.oracle,
  ]

  # A newer AlmaLinux image must not recreate the database.
  lifecycle {
    ignore_changes = [ami]
  }
}

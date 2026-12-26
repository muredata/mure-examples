# Passwords are generated here and stored only in Secrets Manager. ephemeral and secret_string_wo
# keep them out of the Terraform state and plans.
#
# Oracle reads them once, when the machine is created. To change them, raise
# oracle_password_version, which also recreates the machine (and its data).

locals {
  oracle_password_version = 1
}

ephemeral "random_password" "oracle" {
  for_each = toset(["admin", "demo", "glue_reader"])

  length      = 24
  special     = false
  min_lower   = 1
  min_upper   = 1
  min_numeric = 1
}

# For the Oracle machine only: administrator and schema owner.
resource "aws_secretsmanager_secret" "oracle_admin" {
  name                    = "secret-${local.basename}-oracle-admin"
  description             = "Oracle administrator and DEMO schema owner"
  recovery_window_in_days = 0
}

resource "aws_secretsmanager_secret_version" "oracle_admin" {
  secret_id = aws_secretsmanager_secret.oracle_admin.id

  secret_string_wo = jsonencode({
    admin_password = ephemeral.random_password.oracle["admin"].result
    demo_password  = ephemeral.random_password.oracle["demo"].result
  })
  secret_string_wo_version = local.oracle_password_version
}

# For Glue: a user that can only read the views.
resource "aws_secretsmanager_secret" "oracle_reader" {
  name                    = "secret-${local.basename}-oracle-glue"
  description             = "Read-only Oracle user for Glue"
  recovery_window_in_days = 0
}

resource "aws_secretsmanager_secret_version" "oracle_reader" {
  secret_id = aws_secretsmanager_secret.oracle_reader.id

  secret_string_wo = jsonencode({
    username = "GLUE_READER"
    password = ephemeral.random_password.oracle["glue_reader"].result
  })
  secret_string_wo_version = local.oracle_password_version
}

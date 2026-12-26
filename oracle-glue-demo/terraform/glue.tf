# Data Catalog databases, one per layer, and the three jobs that move data between them.

locals {
  ojdbc_version = "23.5.0.24.07"
  gold_table    = "dept_expense_totals"
  artifacts     = "s3://${aws_s3_bucket.main["artifacts"].id}"

  # Glue takes several Spark settings as a single --conf value.
  iceberg_conf = join(" --conf ", [
    "spark.sql.extensions=org.apache.iceberg.spark.extensions.IcebergSparkSessionExtensions",
    "spark.sql.catalog.glue_catalog=org.apache.iceberg.spark.SparkCatalog",
    "spark.sql.catalog.glue_catalog.catalog-impl=org.apache.iceberg.aws.glue.GlueCatalog",
    "spark.sql.catalog.glue_catalog.io-impl=org.apache.iceberg.aws.s3.S3FileIO",
    "spark.sql.catalog.glue_catalog.warehouse=s3://${aws_s3_bucket.main["bronze"].id}/warehouse",
  ])

  # The Step Functions state machines add the arguments that change per table.
  glue_jobs = {
    ingest_to_bronze = {
      in_vpc              = true
      max_concurrent_runs = 3
      arguments = {
        "--extra-jars"    = "${local.artifacts}/${aws_s3_object.ojdbc.key}"
        "--secret_id"     = aws_secretsmanager_secret.oracle_reader.name
        "--jdbc_url"      = "jdbc:oracle:thin:@//${aws_instance.oracle.private_ip}:${local.oracle_port}/${local.oracle_service}"
        "--source_schema" = "DEMO"
        "--bronze_db"     = aws_glue_catalog_database.main["bronze"].name
      }
    }
    bronze_to_silver = {
      in_vpc              = false
      max_concurrent_runs = 2
      arguments = {
        "--bronze_db" = aws_glue_catalog_database.main["bronze"].name
        "--silver_db" = aws_glue_catalog_database.main["silver"].name
      }
    }
    silver_to_gold = {
      in_vpc              = false
      max_concurrent_runs = 1
      arguments = {
        "--silver_db"  = aws_glue_catalog_database.main["silver"].name
        "--gold_db"    = aws_glue_catalog_database.main["gold"].name
        "--gold_table" = local.gold_table
      }
    }
  }
}

resource "aws_glue_catalog_database" "main" {
  for_each = toset(["bronze", "silver", "gold"])

  name         = "${replace(local.basename, "-", "_")}_${each.key}"
  location_uri = "s3://${aws_s3_bucket.main[each.key].id}/warehouse"
}

# --- Code and Oracle JDBC driver -----------------------------------------------------

resource "aws_s3_object" "job" {
  for_each = toset(["ingest_to_bronze", "bronze_to_silver", "silver_to_gold"])

  bucket      = aws_s3_bucket.main["artifacts"].id
  key         = "glue/${each.key}.py"
  source      = "${path.module}/../glue/${each.key}.py"
  source_hash = filemd5("${path.module}/../glue/${each.key}.py")
}

resource "terraform_data" "ojdbc" {
  triggers_replace = local.ojdbc_version

  provisioner "local-exec" {
    command = "mkdir -p .artifacts && curl -sSfL -o .artifacts/ojdbc11-${local.ojdbc_version}.jar https://repo1.maven.org/maven2/com/oracle/database/jdbc/ojdbc11/${local.ojdbc_version}/ojdbc11-${local.ojdbc_version}.jar"

    working_dir = path.module
  }
}

resource "aws_s3_object" "ojdbc" {
  bucket     = aws_s3_bucket.main["artifacts"].id
  key        = "jars/ojdbc11-${local.ojdbc_version}.jar"
  source     = "${path.module}/.artifacts/ojdbc11-${local.ojdbc_version}.jar"
  depends_on = [terraform_data.ojdbc]
}

# --- Permissions ---------------------------------------------------------------------

resource "aws_iam_role" "glue" {
  name = "role-${local.basename}-glue"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "glue.amazonaws.com" }
    }]
  })
}

# Data Catalog, logs and the network interfaces of the job that runs in the VPC.
resource "aws_iam_role_policy_attachment" "glue_service" {
  role       = aws_iam_role.glue.name
  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/service-role/AWSGlueServiceRole"
}

resource "aws_iam_role_policy" "glue" {
  name = "data-and-oracle-secret"
  role = aws_iam_role.glue.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["s3:ListBucket", "s3:GetBucketLocation"]
        Resource = [for bucket in aws_s3_bucket.main : bucket.arn]
      },
      {
        Effect   = "Allow"
        Action   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
        Resource = [for bucket in aws_s3_bucket.main : "${bucket.arn}/*"]
      },
      {
        Effect   = "Allow"
        Action   = "secretsmanager:GetSecretValue"
        Resource = aws_secretsmanager_secret.oracle_reader.arn
      },
    ]
  })
}

# --- Jobs ----------------------------------------------------------------------------

# Only places the ingest job in the private subnet. The job gets the Oracle address from an
# argument and the password from Secrets Manager, so neither is stored here.
resource "aws_glue_connection" "vpc" {
  name            = "conn-${local.basename}-vpc"
  connection_type = "NETWORK"

  physical_connection_requirements {
    availability_zone      = aws_subnet.private.availability_zone
    subnet_id              = aws_subnet.private.id
    security_group_id_list = [aws_security_group.glue.id]
  }
}

resource "aws_glue_job" "main" {
  for_each = local.glue_jobs

  name              = "glue-${local.basename}-${replace(each.key, "_", "-")}"
  role_arn          = aws_iam_role.glue.arn
  glue_version      = "5.0"
  worker_type       = "G.1X"
  number_of_workers = 2
  timeout           = 20 # Minutes. Limits the cost of a job that hangs.
  connections       = each.value.in_vpc ? [aws_glue_connection.vpc.name] : []

  command {
    name            = "glueetl"
    python_version  = "3"
    script_location = "${local.artifacts}/${aws_s3_object.job[each.key].key}"
  }

  default_arguments = merge({
    "--job-language"                     = "python"
    "--datalake-formats"                 = "iceberg"
    "--conf"                             = local.iceberg_conf
    "--TempDir"                          = "${local.artifacts}/tmp/glue/"
    "--enable-metrics"                   = "true"
    "--enable-continuous-cloudwatch-log" = "true"
  }, each.value.arguments)

  execution_property {
    max_concurrent_runs = each.value.max_concurrent_runs
  }
}

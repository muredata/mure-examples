# Athena workgroup, with every query in athena/ saved in it. The first part of the file name is
# the layer the query reads.

locals {
  athena_queries = {
    for file in fileset("${path.module}/../athena", "*.sql") :
    trimsuffix(file, ".sql") => {
      layer = split("_", file)[0]
      sql   = file("${path.module}/../athena/${file}")
    }
  }
}

resource "aws_athena_workgroup" "main" {
  name          = "wg-${local.basename}"
  force_destroy = true

  configuration {
    result_configuration {
      output_location = "${local.artifacts}/tmp/athena/"
    }
  }
}

resource "aws_athena_named_query" "main" {
  for_each = local.athena_queries

  name      = each.key
  workgroup = aws_athena_workgroup.main.id
  database  = aws_glue_catalog_database.main[each.value.layer].name
  query     = each.value.sql
}

output "region" {
  description = "AWS Region of the demo."
  value       = var.region
}

output "oracle_instance_id" {
  description = "Oracle machine. Open a shell with: aws ssm start-session --target <id>"
  value       = aws_instance.oracle.id
}

output "buckets" {
  description = "S3 buckets, one per layer plus one for scripts and temporary files."
  value       = { for name, bucket in aws_s3_bucket.main : name => bucket.id }
}

output "databases" {
  description = "Data Catalog databases, one per layer."
  value       = { for layer, database in aws_glue_catalog_database.main : layer => database.name }
}

output "pipelines" {
  description = "Step Functions state machines."
  value       = { for name, machine in aws_sfn_state_machine.main : name => machine.arn }
}

output "athena_workgroup" {
  description = "Athena workgroup with the saved queries."
  value       = aws_athena_workgroup.main.name
}

output "athena_queries" {
  description = "Saved Athena queries."
  value       = { for name, query in aws_athena_named_query.main : name => query.id }
}

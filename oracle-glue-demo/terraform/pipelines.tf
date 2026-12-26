# Two Step Functions state machines run the Glue jobs:
#   weekly  employees and departments: Oracle -> bronze -> silver
#   daily   expenses:                  Oracle -> bronze -> silver -> gold
# The first weekly run has to finish before the first daily one, because gold joins all three.

locals {
  # Settings shared by every step: start a Glue job, wait for it, and retry if AWS is busy.
  glue_step = {
    Type     = "Task"
    Resource = "arn:${data.aws_partition.current.partition}:states:::glue:startJobRun.sync"
    Retry = [{
      ErrorEquals     = ["Glue.ConcurrentRunsExceededException", "Glue.ThrottlingException"]
      IntervalSeconds = 30
      MaxAttempts     = 5
      BackoffRate     = 1.5
    }]
  }

  # No --watermark_column here: Glue drops empty arguments, and snapshots don't use it.
  weekly_tables = {
    IngestEmployees   = { "--source_view" = "V_EMPLOYEES", "--bronze_table" = "employees", "--load_mode" = "snapshot" }
    IngestDepartments = { "--source_view" = "V_DEPARTMENTS", "--bronze_table" = "departments", "--load_mode" = "snapshot" }
  }

  pipelines = {
    weekly = {
      schedule = var.weekly_schedule
      definition = {
        Comment = "Employees and departments: Oracle -> bronze -> silver"
        StartAt = "IngestToBronze"
        States = {
          IngestToBronze = {
            Type = "Parallel"
            Next = "BronzeToSilver"
            Branches = [for name, arguments in local.weekly_tables : {
              StartAt = name
              States = {
                (name) = merge(local.glue_step, {
                  Parameters = { JobName = aws_glue_job.main["ingest_to_bronze"].name, Arguments = arguments }
                  End        = true
                })
              }
            }]
          }
          BronzeToSilver = merge(local.glue_step, {
            Parameters = {
              JobName   = aws_glue_job.main["bronze_to_silver"].name
              Arguments = { "--tables" = "employees:emp_id:_ingested_at,departments:dept_id:_ingested_at" }
            }
            End = true
          })
        }
      }
    }
    daily = {
      schedule = var.daily_schedule
      definition = {
        Comment = "Expenses: Oracle -> bronze -> silver -> gold"
        StartAt = "IngestToBronze"
        States = {
          IngestToBronze = merge(local.glue_step, {
            Parameters = {
              JobName = aws_glue_job.main["ingest_to_bronze"].name
              Arguments = {
                "--source_view"      = "V_EMPLOYEE_EXPENSES"
                "--bronze_table"     = "employee_expenses"
                "--load_mode"        = "incremental"
                "--watermark_column" = "last_modified"
              }
            }
            Next = "BronzeToSilver"
          })
          BronzeToSilver = merge(local.glue_step, {
            Parameters = {
              JobName   = aws_glue_job.main["bronze_to_silver"].name
              Arguments = { "--tables" = "employee_expenses:expense_id:last_modified" }
            }
            Next = "SilverToGold"
          })
          SilverToGold = merge(local.glue_step, {
            Parameters = { JobName = aws_glue_job.main["silver_to_gold"].name }
            End        = true
          })
        }
      }
    }
  }
}

resource "aws_sfn_state_machine" "main" {
  for_each = local.pipelines

  name       = "sfn-${local.basename}-${each.key}"
  role_arn   = aws_iam_role.pipelines.arn
  definition = jsonencode(each.value.definition)
  depends_on = [aws_iam_role_policy.pipelines]
}

resource "aws_iam_role" "pipelines" {
  name = "role-${local.basename}-pipelines"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "states.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy" "pipelines" {
  name = "run-glue-jobs"
  role = aws_iam_role.pipelines.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["glue:StartJobRun", "glue:GetJobRun", "glue:GetJobRuns", "glue:BatchStopJobRun"]
      Resource = [for job in aws_glue_job.main : job.arn]
    }]
  })
}

# --- Schedules -----------------------------------------------------------------------

resource "aws_scheduler_schedule" "main" {
  for_each = local.pipelines

  name                = "sch-${local.basename}-${each.key}"
  schedule_expression = each.value.schedule
  state               = var.enable_schedules ? "ENABLED" : "DISABLED"

  flexible_time_window {
    mode = "OFF"
  }

  target {
    arn      = aws_sfn_state_machine.main[each.key].arn
    role_arn = aws_iam_role.scheduler.arn
  }
}

resource "aws_iam_role" "scheduler" {
  name = "role-${local.basename}-scheduler"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "scheduler.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy" "scheduler" {
  name = "start-pipelines"
  role = aws_iam_role.scheduler.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = "states:StartExecution"
      Resource = [for machine in aws_sfn_state_machine.main : machine.arn]
    }]
  })
}

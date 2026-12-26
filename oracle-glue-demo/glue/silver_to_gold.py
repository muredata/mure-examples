"""Silver -> gold: total expenses per department. Small, so it is rebuilt on every run."""
import sys

from awsglue.context import GlueContext
from awsglue.job import Job
from awsglue.utils import getResolvedOptions
from pyspark.context import SparkContext
from pyspark.sql import functions as F

args = getResolvedOptions(sys.argv, ["JOB_NAME", "silver_db", "gold_db", "gold_table"])

glue = GlueContext(SparkContext.getOrCreate())
spark = glue.spark_session
job = Job(glue)
job.init(args["JOB_NAME"], args)

silver = f"glue_catalog.{args['silver_db']}"
target = f"glue_catalog.{args['gold_db']}.{args['gold_table']}"

totals = (
    spark.table(f"{silver}.employee_expenses")
    .join(spark.table(f"{silver}.employees"), "emp_id")
    .join(spark.table(f"{silver}.departments"), "dept_id")
    .groupBy("dept_id", "dept_name", "location")
    .agg(
        F.count("expense_id").alias("expense_count"),
        F.sum("amount").alias("total_expenses"),
        F.round(F.avg("amount"), 2).alias("avg_expense"),
    )
)
totals.writeTo(target).using("iceberg").tableProperty("format-version", "2").createOrReplace()

print(f"Rebuilt {target}")
job.commit()

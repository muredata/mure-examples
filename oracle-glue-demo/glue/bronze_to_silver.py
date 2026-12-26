"""Bronze -> silver: keeps the latest version of each row.

--tables is a comma-separated list of table:key_column:order_column, for example
employees:emp_id:_ingested_at,departments:dept_id:_ingested_at

Only reads bronze rows newer than the newest one in silver. To rebuild a silver table from
scratch, drop it and run the job again.
"""
import sys

from awsglue.context import GlueContext
from awsglue.job import Job
from awsglue.utils import getResolvedOptions
from pyspark.context import SparkContext
from pyspark.sql import Window
from pyspark.sql import functions as F

args = getResolvedOptions(sys.argv, ["JOB_NAME", "bronze_db", "silver_db", "tables"])

glue = GlueContext(SparkContext.getOrCreate())
spark = glue.spark_session
job = Job(glue)
job.init(args["JOB_NAME"], args)


def merge_latest(table: str, key: str, order: str) -> None:
    source = f"glue_catalog.{args['bronze_db']}.{table}"
    target = f"glue_catalog.{args['silver_db']}.{table}"
    target_exists = spark.catalog.tableExists(target)

    new_rows = spark.table(source)
    if target_exists:
        watermark = spark.table(target).agg(F.max(order)).first()[0]
        if watermark is not None:
            new_rows = new_rows.where(F.col(order) > F.lit(watermark))

    # The same key can appear several times in one batch: keep the newest.
    newest_first = Window.partitionBy(key).orderBy(F.col(order).desc())
    latest = (
        new_rows.withColumn("_rank", F.row_number().over(newest_first))
        .where("_rank = 1")
        .drop("_rank")
        .persist()
    )
    count = latest.count()

    if not target_exists:
        latest.writeTo(target).using("iceberg").tableProperty("format-version", "2").create()
    elif count:
        latest.createOrReplaceTempView("latest")
        spark.sql(
            f"""
            MERGE INTO {target} t
            USING latest s
            ON t.{key} = s.{key}
            WHEN MATCHED AND s.{order} > t.{order} THEN UPDATE SET *
            WHEN NOT MATCHED THEN INSERT *
            """
        )

    latest.unpersist()
    print(f"Merged {count} row(s) into {target}")


for spec in args["tables"].split(","):
    merge_latest(*spec.strip().split(":"))

job.commit()

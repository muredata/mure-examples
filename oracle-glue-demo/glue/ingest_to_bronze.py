"""Oracle view -> bronze Iceberg table. Bronze is append-only.

--load_mode snapshot     Reads the whole view and appends a full copy.
--load_mode incremental  Reads only rows whose --watermark_column is newer than the newest
                         value already in bronze.
"""
import json
import sys

import boto3
from awsglue.context import GlueContext
from awsglue.job import Job
from awsglue.utils import getResolvedOptions
from pyspark.context import SparkContext
from pyspark.sql import functions as F

# Glue drops arguments with an empty value, so snapshot loads leave --watermark_column out.
OPTIONAL = [name for name in ["watermark_column"] if f"--{name}" in sys.argv]
args = getResolvedOptions(
    sys.argv,
    [
        "JOB_NAME",
        "secret_id",
        "jdbc_url",
        "source_schema",
        "source_view",
        "bronze_db",
        "bronze_table",
        "load_mode",
        *OPTIONAL,
    ],
)
load_mode = args["load_mode"]
watermark_column = args.get("watermark_column")
source = f"{args['source_schema']}.{args['source_view']}"
target = f"glue_catalog.{args['bronze_db']}.{args['bronze_table']}"

if load_mode not in ("snapshot", "incremental"):
    raise ValueError(f"load_mode must be snapshot or incremental, not {load_mode!r}")
if load_mode == "incremental" and not watermark_column:
    raise ValueError("incremental loads need --watermark_column")

glue = GlueContext(SparkContext.getOrCreate())
spark = glue.spark_session
job = Job(glue)
job.init(args["JOB_NAME"], args)

target_exists = spark.catalog.tableExists(target)

query = f"SELECT * FROM {source}"
if load_mode == "incremental" and target_exists:
    # Microseconds matter: rounding down to seconds would read the last rows again every time.
    watermark = (
        spark.table(target)
        .agg(F.date_format(F.max(watermark_column), "yyyy-MM-dd HH:mm:ss.SSSSSS"))
        .first()[0]
    )
    if watermark:
        query += (
            f" WHERE {watermark_column} > "
            f"TO_TIMESTAMP('{watermark}', 'YYYY-MM-DD HH24:MI:SS.FF6')"
        )
print(f"Reading from Oracle: {query}")

secret = json.loads(
    boto3.client("secretsmanager").get_secret_value(SecretId=args["secret_id"])["SecretString"]
)
rows = (
    spark.read.format("jdbc")
    .option("url", args["jdbc_url"])
    .option("driver", "oracle.jdbc.OracleDriver")
    .option("user", secret["username"])
    .option("password", secret["password"])
    .option("dbtable", f"({query}) src")
    .load()
)
# Persisted so that counting and writing use the same read of Oracle.
rows = (
    rows.toDF(*[name.lower() for name in rows.columns])
    .withColumn("_ingested_at", F.current_timestamp())
    .persist()
)
count = rows.count()

if not target_exists:
    # Partitioned by the column that later reads filter on.
    (
        rows.writeTo(target)
        .using("iceberg")
        .tableProperty("format-version", "2")
        .partitionedBy(F.days(watermark_column or "_ingested_at"))
        .create()
    )
elif count:
    rows.writeTo(target).append()

print(f"Added {count} row(s) to {target}")
job.commit()

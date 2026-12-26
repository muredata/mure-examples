An example to load Oracle into an Iceberg lakehouse on AWS, using Glue.

This deploys the following resources:

VPC:
- Private subnet, NAT gateway and S3 endpoint
- Oracle 23ai Free on EC2, with sample data

Lakehouse:
- Bronze, silver and gold S3 buckets, with Iceberg tables
- Athena workgroup and queries

Pipelines:
- Three Glue jobs: Oracle to bronze, bronze to silver, silver to gold
- Two Step Functions: `weekly` (employees, departments) and `daily` (expenses)

## Instructions

Make sure you have the [AWS CLI](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html), [Terraform](https://developer.hashicorp.com/terraform/install) and [jq](https://jqlang.org/download/) installed.

1. In `terraform`, run Terraform
    ```console
    $ aws login
    $ terraform init
    $ terraform apply
    ```
2. In `oracle-glue-demo`, run the demo
    ```console
    $ ./demo.sh wait-oracle
    $ ./demo.sh weekly
    $ ./demo.sh daily
    $ ./demo.sh query gold_dept_expense_totals
    ```

## Notes

- Run `./demo.sh changes` to change rows in Oracle, then load again to see them in each layer.
- Run `weekly` before `daily` the first time. Each load takes several minutes, mostly Glue starting up.
- `terraform destroy` also deletes the data.

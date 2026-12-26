#!/bin/bash
# Drives the demo after terraform apply. Run ./demo.sh with no arguments for the commands.
set -euo pipefail
cd "$(dirname "$0")/terraform"

usage() {
  cat <<'TEXT'
Usage: ./demo.sh <command>

  wait-oracle     Wait until Oracle is installed and has the sample data
  weekly          Load employees and departments: Oracle -> bronze -> silver
  daily           Load expenses: Oracle -> bronze -> silver -> gold
  changes         Change some rows in Oracle (oracle/03_changes.sql)
  queries         List the saved Athena queries
  query <name>    Run a saved Athena query, for example: query gold_dept_expense_totals
TEXT
}

fail() {
  echo "Error: $*" >&2
  exit 1
}

# output <name> [key]: a Terraform output, or one key of a map output.
output() {
  local value
  value=$(terraform output -json "$1" 2>/dev/null) || fail "no Terraform output '$1'. Run terraform apply first."
  if [ $# -gt 1 ]; then
    jq -er --arg key "$2" '.[$key]' <<<"$value" || fail "'$2' not found in $1"
  else
    jq -er . <<<"$value"
  fi
}

# on_oracle <command>: runs a command on the Oracle machine through Systems Manager.
on_oracle() {
  local instance id status
  instance=$(output oracle_instance_id)
  id=$(aws ssm send-command --instance-ids "$instance" --document-name AWS-RunShellScript \
    --parameters "$(jq -n --arg command "$1" '{commands: [$command]}')" \
    --query Command.CommandId --output text) || return 1
  while true; do
    sleep 2
    status=$(aws ssm get-command-invocation --instance-id "$instance" --command-id "$id" \
      --query Status --output text 2>/dev/null || echo Pending)
    case "$status" in
      Pending | InProgress | Delayed) ;;
      *) break ;;
    esac
  done
  aws ssm get-command-invocation --instance-id "$instance" --command-id "$id" \
    --query '[StandardOutputContent, StandardErrorContent]' --output json | jq -r '.[] | select(. != "")'
  [ "$status" = Success ]
}

wait_oracle() {
  local status
  echo "Waiting for Oracle. The installation usually takes 10 minutes or more."
  while true; do
    # Fails while the machine boots and isn't registered in Systems Manager yet.
    status=$(on_oracle 'cat /opt/demo/status' 2>/dev/null || echo starting)
    echo "$(date +%H:%M:%S) $status"
    case "$status" in
      ready) return ;;
      failed) fail "the installation failed. See /var/log/oracle-bootstrap.log on the machine." ;;
    esac
    sleep 20
  done
}

run_pipeline() {
  local machine execution status
  machine=$(output pipelines "$1")
  execution=$(aws stepfunctions start-execution --state-machine-arn "$machine" --query executionArn --output text)
  echo "Running the $1 load. It takes several minutes: each Glue job starts Spark from scratch."
  while true; do
    status=$(aws stepfunctions describe-execution --execution-arn "$execution" --query status --output text)
    echo "$(date +%H:%M:%S) $status"
    case "$status" in
      RUNNING) sleep 15 ;;
      SUCCEEDED) return ;;
      *) fail "the $1 load ended as $status. Open the execution in Step Functions: $execution" ;;
    esac
  done
}

run_query() {
  local query workgroup sql database execution status
  query=$(output athena_queries "$1")
  workgroup=$(output athena_workgroup)
  query=$(aws athena get-named-query --named-query-id "$query" --query NamedQuery --output json)
  sql=$(jq -r .QueryString <<<"$query")
  database=$(jq -r .Database <<<"$query")
  execution=$(aws athena start-query-execution --work-group "$workgroup" --query-string "$sql" \
    --query-execution-context "Database=$database" --query QueryExecutionId --output text)
  while true; do
    sleep 1
    status=$(aws athena get-query-execution --query-execution-id "$execution" \
      --query QueryExecution.Status.State --output text)
    case "$status" in
      QUEUED | RUNNING) ;;
      SUCCEEDED) break ;;
      *) fail "$(aws athena get-query-execution --query-execution-id "$execution" \
        --query QueryExecution.Status.StateChangeReason --output text)" ;;
    esac
  done
  aws athena get-query-results --query-execution-id "$execution" --output json |
    jq -r '.ResultSet.Rows[] | [.Data[] | .VarCharValue // "-"] | join("|")' | column -t -s '|'
}

command=${1:-help}
case "$command" in
  help | -h | --help) usage; exit ;;
esac

for tool in terraform aws jq; do
  command -v "$tool" >/dev/null || fail "$tool is not installed"
done
AWS_REGION=$(output region)
export AWS_REGION

case "$command" in
  wait-oracle) wait_oracle ;;
  weekly | daily) run_pipeline "$command" ;;
  changes) on_oracle '/opt/demo/run_sql.sh /opt/demo/sql/03_changes.sql' ;;
  queries) output athena_queries | jq -r 'keys[]' ;;
  query) [ $# -eq 2 ] || fail "usage: ./demo.sh query <name>"; run_query "$2" ;;
  *) usage; exit 1 ;;
esac

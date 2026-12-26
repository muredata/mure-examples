locals {
  # Names follow <type>-<prefix>-<postfix>[-<role>]: vpc-euw1-ogd-dev, glue-euw1-ogd-dev-ingest-to-bronze
  basename = "${var.prefix}-${var.postfix}"

  tags = merge({
    project     = var.prefix
    environment = var.postfix
    managed_by  = "terraform"
  }, var.tags)
}

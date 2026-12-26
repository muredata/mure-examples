# Private path from serverless compute to the data lake. Serverless runs in Databricks' own
# network, not in the spoke VNet, so it needs its own private endpoints. They are defined at
# account level. Skipped when databricks_account_id is null.

locals {
  serverless_enabled = var.databricks_account_id != null
}

resource "databricks_mws_network_connectivity_config" "main" {
  provider = databricks.account
  count    = local.serverless_enabled ? 1 : 0

  name   = "ncc-${local.basename}"
  region = var.location
}

# Databricks creates these endpoints on its side. The storage account's owner has to approve
# them once: see the serverless_approval_command output.
resource "databricks_mws_ncc_private_endpoint_rule" "storage" {
  provider = databricks.account
  for_each = local.serverless_enabled ? toset(["blob", "dfs"]) : toset([])

  network_connectivity_config_id = databricks_mws_network_connectivity_config.main[0].network_connectivity_config_id
  resource_id                    = azurerm_storage_account.data.id
  group_id                       = each.key
}

resource "databricks_mws_ncc_binding" "main" {
  provider = databricks.account
  count    = local.serverless_enabled ? 1 : 0

  network_connectivity_config_id = databricks_mws_network_connectivity_config.main[0].network_connectivity_config_id
  workspace_id                   = azurerm_databricks_workspace.main.workspace_id
}

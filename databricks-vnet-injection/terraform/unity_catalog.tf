# Unity Catalog on top of the data lake. The metastore is shared by every workspace in the
# region, so everything here is ISOLATED: only this workspace can use it.

resource "databricks_storage_credential" "data" {
  name           = "sc-${local.basename}"
  comment        = "Managed identity of ${azurerm_databricks_access_connector.main.name}"
  isolation_mode = "ISOLATION_MODE_ISOLATED"

  azure_managed_identity {
    access_connector_id = azurerm_databricks_access_connector.main.id
  }
}

resource "databricks_external_location" "lakehouse" {
  name            = "el-${local.basename}-lakehouse"
  url             = "abfss://${azurerm_storage_container.lakehouse.name}@${azurerm_storage_account.data.name}.dfs.core.windows.net/"
  credential_name = databricks_storage_credential.data.name
  isolation_mode  = "ISOLATION_MODE_ISOLATED"

  # Databricks tests read and write access when it creates the location.
  depends_on = [azurerm_role_assignment.access_connector_storage]
}

# Underscores, because names with hyphens need quoting in SQL.
# No force_destroy: Terraform refuses to delete the catalog or schema while they hold tables.
resource "databricks_catalog" "lakehouse" {
  name           = "${replace(local.basename, "-", "_")}_lakehouse"
  comment        = "Managed tables stored in ${azurerm_storage_account.data.name}"
  storage_root   = "${databricks_external_location.lakehouse.url}catalog"
  isolation_mode = "ISOLATED"
}

resource "databricks_schema" "demo" {
  catalog_name = databricks_catalog.lakehouse.name
  name         = "demo"
}

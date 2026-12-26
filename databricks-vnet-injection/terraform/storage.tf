# ADLS Gen2 account for the data. No account keys and no public access: Databricks signs in
# with the access connector's managed identity and connects through private endpoints.

resource "azurerm_databricks_access_connector" "main" {
  name                = "dbac-${local.basename}"
  resource_group_name = azurerm_resource_group.spoke.name
  location            = azurerm_resource_group.spoke.location
  tags                = local.tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_storage_account" "data" {
  name                = "st${local.safe_basename}data"
  resource_group_name = azurerm_resource_group.spoke.name
  location            = azurerm_resource_group.spoke.location

  account_tier             = "Standard"
  account_replication_type = "LRS"
  account_kind             = "StorageV2"
  is_hns_enabled           = true

  min_tls_version                 = "TLS1_2"
  shared_access_key_enabled       = false
  default_to_oauth_authentication = true
  allow_nested_items_to_be_public = false
  local_user_enabled              = false
  public_network_access           = "Disabled"

  network_rules {
    default_action = "Deny"
    bypass         = ["None"]

    # Unity Catalog reaches the account as this connector, even with public access disabled.
    private_link_access {
      endpoint_resource_id = azurerm_databricks_access_connector.main.id
    }
  }

  blob_properties {
    delete_retention_policy {
      days = 7
    }

    container_delete_retention_policy {
      days = 7
    }
  }

  tags = local.tags
}

resource "azurerm_storage_container" "lakehouse" {
  name               = "lakehouse"
  storage_account_id = azurerm_storage_account.data.id
}

resource "azurerm_role_assignment" "access_connector_storage" {
  scope                = azurerm_storage_account.data.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_databricks_access_connector.main.identity[0].principal_id
  principal_type       = "ServicePrincipal"
}

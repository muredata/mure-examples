locals {
  # Storage account that Databricks creates in its managed resource group (DBFS root).
  dbfs_storage_name = "st${local.safe_basename}dbfs"
}

resource "azurerm_databricks_workspace" "main" {
  name                        = "adb-${local.basename}"
  resource_group_name         = azurerm_resource_group.spoke.name
  location                    = azurerm_resource_group.spoke.location
  sku                         = "premium"
  managed_resource_group_name = "rg-${local.basename}-adb-managed"

  # While public access is on, only allowed_ips can sign in (see the IP access list below).
  public_network_access_enabled = var.public_access_enabled

  # Clusters reach the control plane through the private endpoint.
  network_security_group_rules_required = "NoAzureDatabricksRules"

  # Close the workspace's own storage account to public networks too.
  default_storage_firewall_enabled = true
  access_connector_id              = azurerm_databricks_access_connector.main.id

  custom_parameters {
    no_public_ip             = true
    virtual_network_id       = azurerm_virtual_network.spoke.id
    public_subnet_name       = azurerm_subnet.databricks["host"].name
    private_subnet_name      = azurerm_subnet.databricks["container"].name
    storage_account_name     = local.dbfs_storage_name
    storage_account_sku_name = "Standard_LRS"

    public_subnet_network_security_group_association_id  = azurerm_subnet_network_security_group_association.databricks["host"].id
    private_subnet_network_security_group_association_id = azurerm_subnet_network_security_group_association.databricks["container"].id
  }

  tags = local.tags

  depends_on = [
    azurerm_nat_gateway_public_ip_association.spoke,
    azurerm_subnet_nat_gateway_association.databricks,
  ]
}

# --- Workspace settings --------------------------------------------------------------
# These call the workspace itself, so Terraform must run from an allowed IP, or through the
# VPN once public access is off.

resource "databricks_ip_access_list" "allowed" {
  label        = "allowed-ips"
  list_type    = "ALLOW"
  ip_addresses = var.allowed_ips
}

# The list has no effect until this is on. Created second so it never locks us out.
resource "databricks_workspace_conf" "main" {
  custom_config = {
    enableIpAccessLists = "true"
  }

  depends_on = [databricks_ip_access_list.allowed]
}

resource "databricks_secret_scope" "key_vault" {
  name = "key-vault"

  keyvault_metadata {
    resource_id = azurerm_key_vault.main.id
    dns_name    = azurerm_key_vault.main.vault_uri
  }

  # Both change the vault's access policies.
  depends_on = [azurerm_key_vault_access_policy.deployer]
}

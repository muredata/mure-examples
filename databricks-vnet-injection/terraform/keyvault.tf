resource "azurerm_key_vault" "main" {
  name                = "kv-${local.basename}"
  resource_group_name = azurerm_resource_group.spoke.name
  location            = azurerm_resource_group.spoke.location
  tenant_id           = data.azurerm_client_config.current.tenant_id
  sku_name            = "standard"

  # Databricks secret scopes only support vault access policies, not Azure RBAC.
  rbac_authorization_enabled = false

  # Demo setting, so the vault can be destroyed and recreated. Use true in production.
  purge_protection_enabled   = false
  soft_delete_retention_days = 7

  # Everything is denied except private endpoints, the allowed IPs and trusted Microsoft
  # services. Databricks reads secret scopes as a trusted service, not through the spoke VNet,
  # so public access can't be disabled completely.
  public_network_access_enabled = true

  network_acls {
    default_action = "Deny"
    bypass         = "AzureServices"
    ip_rules       = var.public_access_enabled ? var.allowed_ips : []
  }

  tags = local.tags
}

# Lets whoever runs Terraform manage secrets. Databricks adds its own policy (get and list)
# when the secret scope is created.
resource "azurerm_key_vault_access_policy" "deployer" {
  key_vault_id       = azurerm_key_vault.main.id
  tenant_id          = data.azurerm_client_config.current.tenant_id
  object_id          = data.azurerm_client_config.current.object_id
  secret_permissions = ["Get", "List", "Set", "Delete", "Recover", "Purge"]
}

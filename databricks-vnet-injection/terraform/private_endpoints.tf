# Private endpoints for every service, in their own spoke subnet. Each one registers its private
# IP in the matching zone from private_dns.tf.

resource "azurerm_subnet" "private_endpoints" {
  name                            = "snet-${local.basename}-pe"
  resource_group_name             = azurerm_resource_group.spoke.name
  virtual_network_name            = azurerm_virtual_network.spoke.name
  address_prefixes                = [local.spoke_subnets.private_endpoints]
  default_outbound_access_enabled = false

  # Without this, network security group rules don't apply to private endpoints.
  private_endpoint_network_policies = "NetworkSecurityGroupEnabled"
}

resource "azurerm_network_security_group" "private_endpoints" {
  name                = "nsg-${local.basename}-pe"
  resource_group_name = azurerm_resource_group.spoke.name
  location            = azurerm_resource_group.spoke.location
  tags                = local.tags

  # 443 covers storage and Key Vault. The other ports are required by Databricks:
  # https://learn.microsoft.com/azure/databricks/security/network/concepts/privatelink-concepts
  security_rule {
    name                       = "AllowPrivateEndpointClients"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_address_prefixes    = local.private_endpoint_clients
    source_port_range          = "*"
    destination_address_prefix = local.spoke_subnets.private_endpoints
    destination_port_ranges    = ["443", "3306", "6666", "8443-8451"]
  }

  security_rule {
    name                       = "DenyAllInbound"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_address_prefix      = "*"
    source_port_range          = "*"
    destination_address_prefix = "*"
    destination_port_range     = "*"
  }
}

resource "azurerm_subnet_network_security_group_association" "private_endpoints" {
  subnet_id                 = azurerm_subnet.private_endpoints.id
  network_security_group_id = azurerm_network_security_group.private_endpoints.id
}

locals {
  dbfs_storage_id = "${azurerm_databricks_workspace.main.managed_resource_group_id}/providers/Microsoft.Storage/storageAccounts/${local.dbfs_storage_name}"

  # name: added to pe- and psc-. dns_zone: key in local.private_dns_zones.
  private_endpoints = {
    # Web UI, REST API and cluster traffic to the control plane.
    databricks_ui_api = {
      name        = "${azurerm_databricks_workspace.main.name}-ui-api"
      resource_id = azurerm_databricks_workspace.main.id
      subresource = "databricks_ui_api"
      dns_zone    = "databricks"
    }
    dbfs_blob = {
      name        = "${local.dbfs_storage_name}-blob"
      resource_id = local.dbfs_storage_id
      subresource = "blob"
      dns_zone    = "blob"
    }
    dbfs_dfs = {
      name        = "${local.dbfs_storage_name}-dfs"
      resource_id = local.dbfs_storage_id
      subresource = "dfs"
      dns_zone    = "dfs"
    }
    storage_blob = {
      name        = "${azurerm_storage_account.data.name}-blob"
      resource_id = azurerm_storage_account.data.id
      subresource = "blob"
      dns_zone    = "blob"
    }
    storage_dfs = {
      name        = "${azurerm_storage_account.data.name}-dfs"
      resource_id = azurerm_storage_account.data.id
      subresource = "dfs"
      dns_zone    = "dfs"
    }
    key_vault = {
      name        = azurerm_key_vault.main.name
      resource_id = azurerm_key_vault.main.id
      subresource = "vault"
      dns_zone    = "key_vault"
    }
  }
}

resource "azurerm_private_endpoint" "main" {
  for_each = local.private_endpoints

  name                = "pe-${each.value.name}"
  resource_group_name = azurerm_resource_group.spoke.name
  location            = azurerm_resource_group.spoke.location
  subnet_id           = azurerm_subnet.private_endpoints.id
  tags                = local.tags

  private_service_connection {
    name                           = "psc-${each.value.name}"
    private_connection_resource_id = each.value.resource_id
    subresource_names              = [each.value.subresource]
    is_manual_connection           = false
  }

  private_dns_zone_group {
    name                 = "default"
    private_dns_zone_ids = [azurerm_private_dns_zone.main[each.value.dns_zone].id]
  }
}

# Browser sign-in over the private network. Only one can exist per region and DNS zone, and
# every workspace in the region shares it: in production, host it in a dedicated workspace.
resource "azurerm_private_endpoint" "databricks_browser_auth" {
  name                = "pe-${azurerm_databricks_workspace.main.name}-browser-auth"
  resource_group_name = azurerm_resource_group.spoke.name
  location            = azurerm_resource_group.spoke.location
  subnet_id           = azurerm_subnet.private_endpoints.id
  tags                = local.tags

  private_service_connection {
    name                           = "psc-${azurerm_databricks_workspace.main.name}-browser-auth"
    private_connection_resource_id = azurerm_databricks_workspace.main.id
    subresource_names              = ["browser_authentication"]
    is_manual_connection           = false
  }

  private_dns_zone_group {
    name                 = "default"
    private_dns_zone_ids = [azurerm_private_dns_zone.main["databricks"].id]
  }

  # Separate because it has to wait for the ui-api endpoint: both modify the same workspace.
  depends_on = [azurerm_private_endpoint.main]
}

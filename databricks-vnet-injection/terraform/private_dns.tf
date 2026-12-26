# Private DNS zones live in the hub and are linked to both VNets, so the spoke, the hub and
# (through DNS Private Resolver) VPN clients all resolve services to their private endpoints.

locals {
  private_dns_zones = {
    databricks = "privatelink.azuredatabricks.net"
    blob       = "privatelink.blob.core.windows.net"
    dfs        = "privatelink.dfs.core.windows.net"
    key_vault  = "privatelink.vaultcore.azure.net"
  }
}

resource "azurerm_private_dns_zone" "main" {
  for_each = local.private_dns_zones

  name                = each.value
  resource_group_name = azurerm_resource_group.hub.name
  tags                = local.tags
}

# NxDomainRedirect: a name missing from the zone falls back to public DNS. Without it, storage
# accounts that belong to someone else and use Private Link stop resolving, which also affects
# the VPN gateway.

resource "azurerm_private_dns_zone_virtual_network_link" "hub" {
  for_each = azurerm_private_dns_zone.main

  name                = "link-hub"
  private_dns_zone_id = each.value.id
  virtual_network_id  = azurerm_virtual_network.hub.id
  resolution_policy   = "NxDomainRedirect"
  tags                = local.tags
}

resource "azurerm_private_dns_zone_virtual_network_link" "spoke" {
  for_each = azurerm_private_dns_zone.main

  name                = "link-spoke"
  private_dns_zone_id = each.value.id
  virtual_network_id  = azurerm_virtual_network.spoke.id
  resolution_policy   = "NxDomainRedirect"
  tags                = local.tags
}

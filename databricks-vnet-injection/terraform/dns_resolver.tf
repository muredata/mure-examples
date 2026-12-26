# Lets VPN clients resolve the private DNS zones. Azure's own DNS only answers inside a VNet,
# so clients send their queries to this endpoint in the hub. Billed for as long as it exists.

locals {
  # Fixed, because it is written into the VPN client profile. Azure reserves the first four addresses.
  dns_resolver_ip = cidrhost(local.hub_subnets.dns_resolver, 4) # 10.10.0.36
}

resource "azurerm_private_dns_resolver" "main" {
  count = var.enable_dns_resolver ? 1 : 0

  name                = "dnspr-${local.hub_basename}"
  resource_group_name = azurerm_resource_group.hub.name
  location            = azurerm_resource_group.hub.location
  virtual_network_id  = azurerm_virtual_network.hub.id
  tags                = local.tags
}

resource "azurerm_private_dns_resolver_inbound_endpoint" "main" {
  count = var.enable_dns_resolver ? 1 : 0

  name                    = "in-${local.hub_basename}"
  private_dns_resolver_id = azurerm_private_dns_resolver.main[0].id
  location                = azurerm_resource_group.hub.location
  tags                    = local.tags

  ip_configurations {
    subnet_id                    = azurerm_subnet.dns_resolver.id
    private_ip_allocation_method = "Static"
    private_ip_address           = local.dns_resolver_ip
  }
}

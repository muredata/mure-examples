# VPN gateway in the hub, with point-to-site access for laptops. Billed for as long as it
# exists, and can take 45 minutes to create. Site-to-site connections can be added to
# this same gateway later.

resource "azurerm_public_ip" "vpn" {
  count = var.enable_vpn_gateway ? 1 : 0

  name                = "pip-${local.hub_basename}-vgw"
  resource_group_name = azurerm_resource_group.hub.name
  location            = azurerm_resource_group.hub.location
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = ["1", "2", "3"]
  tags                = local.tags
}

resource "azurerm_virtual_network_gateway" "main" {
  count = var.enable_vpn_gateway ? 1 : 0

  name                = "vgw-${local.hub_basename}"
  resource_group_name = azurerm_resource_group.hub.name
  location            = azurerm_resource_group.hub.location
  type                = "Vpn"
  vpn_type            = "RouteBased"
  sku                 = "VpnGw1AZ"
  generation          = "Generation1"

  ip_configuration {
    name                 = "default"
    subnet_id            = azurerm_subnet.gateway.id
    public_ip_address_id = azurerm_public_ip.vpn[0].id
  }

  # Users sign in with Entra ID through Azure VPN Client. Any user in the tenant can connect,
  # which only gives network access: each service still checks its own permissions.
  vpn_client_configuration {
    address_space        = [var.vpn_client_address_space]
    vpn_client_protocols = ["OpenVPN"]
    vpn_auth_types       = ["AAD"]
    aad_tenant           = "https://login.microsoftonline.com/${data.azurerm_client_config.current.tenant_id}/"
    aad_issuer           = "https://sts.windows.net/${data.azurerm_client_config.current.tenant_id}/" # The final slash is required.
    aad_audience         = "c632b3df-fb67-4d84-bdcf-b95ad541b5c8"                                     # Azure VPN Client, registered by Microsoft.
  }

  tags = local.tags
}

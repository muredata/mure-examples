# Spoke: the VNet that Azure Databricks is injected into. The private endpoint subnet is in
# private_endpoints.tf.

resource "azurerm_virtual_network" "spoke" {
  name                = "vnet-${local.basename}"
  resource_group_name = azurerm_resource_group.spoke.name
  location            = azurerm_resource_group.spoke.location
  address_space       = [var.spoke_address_space]
  tags                = local.tags
}

# --- Databricks subnets --------------------------------------------------------------
# "host" and "container" are what the Databricks API calls the public and private subnets.
# Neither has public IPs.

resource "azurerm_subnet" "databricks" {
  for_each = {
    host      = local.spoke_subnets.databricks_host
    container = local.spoke_subnets.databricks_container
  }

  name                            = "snet-${local.basename}-adb-${each.key}"
  resource_group_name             = azurerm_resource_group.spoke.name
  virtual_network_name            = azurerm_virtual_network.spoke.name
  address_prefixes                = [each.value]
  default_outbound_access_enabled = false

  delegation {
    name = "databricks"

    service_delegation {
      name = "Microsoft.Databricks/workspaces"
      actions = [
        "Microsoft.Network/virtualNetworks/subnets/join/action",
        "Microsoft.Network/virtualNetworks/subnets/prepareNetworkPolicies/action",
        "Microsoft.Network/virtualNetworks/subnets/unprepareNetworkPolicies/action",
      ]
    }
  }
}

# Databricks adds and manages its own rules in this group: don't define any here.
resource "azurerm_network_security_group" "databricks" {
  name                = "nsg-${local.basename}-adb"
  resource_group_name = azurerm_resource_group.spoke.name
  location            = azurerm_resource_group.spoke.location
  tags                = local.tags
}

resource "azurerm_subnet_network_security_group_association" "databricks" {
  for_each = azurerm_subnet.databricks

  subnet_id                 = each.value.id
  network_security_group_id = azurerm_network_security_group.databricks.id
}

# --- Outbound internet for classic clusters ------------------------------------------

resource "azurerm_public_ip" "nat" {
  name                = "pip-${local.basename}-nat"
  resource_group_name = azurerm_resource_group.spoke.name
  location            = azurerm_resource_group.spoke.location
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.tags
}

resource "azurerm_nat_gateway" "spoke" {
  name                = "ng-${local.basename}"
  resource_group_name = azurerm_resource_group.spoke.name
  location            = azurerm_resource_group.spoke.location
  sku_name            = "Standard"
  tags                = local.tags
}

resource "azurerm_nat_gateway_public_ip_association" "spoke" {
  nat_gateway_id       = azurerm_nat_gateway.spoke.id
  public_ip_address_id = azurerm_public_ip.nat.id
}

resource "azurerm_subnet_nat_gateway_association" "databricks" {
  for_each = azurerm_subnet.databricks

  subnet_id      = each.value.id
  nat_gateway_id = azurerm_nat_gateway.spoke.id
}

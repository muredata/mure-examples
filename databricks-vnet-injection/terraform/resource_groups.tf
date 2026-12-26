resource "azurerm_resource_group" "hub" {
  name     = "rg-${local.hub_basename}"
  location = var.location
  tags     = local.tags
}

resource "azurerm_resource_group" "spoke" {
  name     = "rg-${local.basename}"
  location = var.location
  tags     = local.tags
}

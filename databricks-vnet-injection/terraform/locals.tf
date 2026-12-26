locals {
  # Names follow <type>-<prefix>-<postfix>[-<role>]:       rg-weu-adl-dev, rg-weu-adl-dev-hub
  # Services that reject hyphens use the compact form:     stweuadldevdata
  basename      = "${var.prefix}-${var.postfix}"
  safe_basename = replace(local.basename, "-", "")
  hub_basename  = "${local.basename}-hub"

  tags = merge({
    project     = var.prefix
    environment = var.postfix
    managed_by  = "terraform"
  }, var.tags)

  # Hub (/22). 10.10.1.0/26 is left free for a future AzureFirewallSubnet.
  hub_subnets = {
    gateway      = cidrsubnet(var.hub_address_space, 5, 0) # 10.10.0.0/27
    dns_resolver = cidrsubnet(var.hub_address_space, 6, 2) # 10.10.0.32/28
  }

  # Spoke (/20). The Databricks subnets can't be shared with anything else.
  spoke_subnets = {
    databricks_host      = cidrsubnet(var.spoke_address_space, 4, 0)  # 10.30.0.0/24
    databricks_container = cidrsubnet(var.spoke_address_space, 4, 1)  # 10.30.1.0/24
    private_endpoints    = cidrsubnet(var.spoke_address_space, 7, 16) # 10.30.2.0/27
  }

  # Networks allowed to reach the private endpoints.
  private_endpoint_clients = concat(
    [var.hub_address_space, var.spoke_address_space],
    var.enable_vpn_gateway ? [var.vpn_client_address_space] : [],
  )
}

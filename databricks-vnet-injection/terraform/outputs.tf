output "resource_groups" {
  description = "Hub and spoke resource group names."
  value = {
    hub   = azurerm_resource_group.hub.name
    spoke = azurerm_resource_group.spoke.name
  }
}

output "nat_public_ip" {
  description = "Public IP that classic clusters use for outbound traffic."
  value       = azurerm_public_ip.nat.ip_address
}

output "databricks_url" {
  description = "Databricks workspace URL."
  value       = "https://${azurerm_databricks_workspace.main.workspace_url}"
}

output "storage_account" {
  description = "Data lake storage account name."
  value       = azurerm_storage_account.data.name
}

output "key_vault" {
  description = "Key Vault name."
  value       = azurerm_key_vault.main.name
}

output "serverless_approval_command" {
  description = "Run once after the first apply to approve the serverless private endpoints on the storage account."
  value = local.serverless_enabled ? join(" ", [
    "az network private-endpoint-connection list --id ${azurerm_storage_account.data.id}",
    "--query \"[?properties.privateLinkServiceConnectionState.status=='Pending'].id\" -o tsv",
    "| xargs -n1 az network private-endpoint-connection approve --description Databricks-serverless --id",
  ]) : null
}

output "demo_schema" {
  description = "Unity Catalog schema whose tables are stored in the data lake."
  value       = databricks_schema.demo.id
}

output "vpn_profile_command" {
  description = "Prints the download link of the VPN client profile."
  value       = var.enable_vpn_gateway ? "az network vnet-gateway vpn-client generate -g ${azurerm_resource_group.hub.name} -n ${azurerm_virtual_network_gateway.main[0].name}" : null
}

output "dns_resolver_ip" {
  description = "DNS server to add to the VPN client profile."
  value       = var.enable_dns_resolver ? local.dns_resolver_ip : null
}

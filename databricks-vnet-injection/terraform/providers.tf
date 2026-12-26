provider "azurerm" {
  subscription_id = var.subscription_id

  # Use Entra ID instead of account keys for storage data operations.
  storage_use_azuread = true

  features {}
}

# Whoever runs Terraform.
data "azurerm_client_config" "current" {}

# Workspace-level provider. Signs in with your Azure CLI session (az login).
provider "databricks" {
  host                        = azurerm_databricks_workspace.main.workspace_url
  azure_workspace_resource_id = azurerm_databricks_workspace.main.id
  auth_type                   = "azure-cli"
}

# Account-level provider, only used by serverless.tf. Needs the account admin role.
provider "databricks" {
  alias      = "account"
  host       = "https://accounts.azuredatabricks.net"
  account_id = var.databricks_account_id
  auth_type  = "azure-cli"
}

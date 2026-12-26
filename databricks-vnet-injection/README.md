An example to deploy Azure Databricks using VNet injection, in a spoke VNet.

This deploys the following resources:

Hub VNet:
- Private DNS zones
- VPN gateway and DNS Private Resolver (optional)

Spoke VNet:
- Databricks subnets, NAT gateway and private endpoints
- Storage account and Key Vault

Databricks:
- Workspace, Unity Catalog and Key Vault secret scope
- Serverless private access to storage (optional)

## Instructions

Make sure you have the [Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli) and [Terraform](https://developer.hashicorp.com/terraform/install) installed.

1. In `terraform`, copy `terraform.tfvars.example` to `terraform.tfvars` and update it
2. Run Terraform
    ```console
    $ az login
    $ terraform init
    $ terraform apply
    ```

## Notes

- Set `public_access_enabled = false` only once the VPN works, or Terraform can't reach the workspace.
- Serverless needs `databricks_account_id` and the `serverless_approval_command` output, run once.
- After `terraform destroy`, delete the `*-adb-managed` resource group if it is still there.

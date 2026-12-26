terraform {
  required_version = ">= 1.10.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 5.16"
    }
    databricks = {
      source  = "databricks/databricks"
      version = "~> 1.149"
    }
  }
}

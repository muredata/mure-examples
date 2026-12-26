variable "subscription_id" {
  description = "Azure subscription to deploy into."
  type        = string
}

variable "location" {
  description = "Azure region for every resource."
  type        = string
  default     = "westeurope"
}

variable "prefix" {
  description = "Start of every resource name: region code and project, for example weu-adl gives rg-weu-adl-dev."
  type        = string
  default     = "weu-adl"

  validation {
    condition     = can(regex("^[a-z][a-z0-9]*(-[a-z0-9]+)*$", var.prefix)) && length(var.prefix) <= 10
    error_message = "prefix must be at most 10 characters: lowercase letters and digits, separated by single hyphens."
  }
}

variable "postfix" {
  description = "End of every resource name: the environment, for example dev."
  type        = string
  default     = "dev"

  validation {
    condition     = can(regex("^[a-z0-9]{1,5}$", var.postfix))
    error_message = "postfix must be 1-5 lowercase letters or digits."
  }
}

variable "hub_address_space" {
  description = "Hub VNet range (/22). Must not overlap the spoke, on-premises networks or VPN client pools."
  type        = string
  default     = "10.10.0.0/22"

  validation {
    condition     = can(cidrnetmask(var.hub_address_space)) && endswith(var.hub_address_space, "/22")
    error_message = "hub_address_space must be an IPv4 /22."
  }
}

variable "spoke_address_space" {
  description = "Spoke VNet range (/20). Must not overlap the hub, on-premises networks or VPN client pools."
  type        = string
  default     = "10.30.0.0/20"

  validation {
    condition     = can(cidrnetmask(var.spoke_address_space)) && endswith(var.spoke_address_space, "/20")
    error_message = "spoke_address_space must be an IPv4 /20."
  }
}

variable "public_access_enabled" {
  description = "Allow the Databricks workspace and Key Vault to be reached from allowed_ips. Set to false once the VPN works."
  type        = bool
  default     = true
}

variable "allowed_ips" {
  description = "Public IPv4 ranges (CIDR) allowed in while public_access_enabled is true. A single address is x.x.x.x/32."
  type        = list(string)

  validation {
    condition     = length(var.allowed_ips) > 0 && alltrue([for ip in var.allowed_ips : can(cidrnetmask(ip)) && try(tonumber(split("/", ip)[1]) >= 16, false)])
    error_message = "allowed_ips needs at least one IPv4 CIDR of /16 or smaller, for example [\"203.0.113.10/32\"]."
  }
}

variable "databricks_account_id" {
  description = "Databricks account ID, from https://accounts.azuredatabricks.net. Enables private access from serverless compute to the data lake. null skips it."
  type        = string
  default     = null

  validation {
    condition     = var.databricks_account_id == null || can(regex("^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$", var.databricks_account_id))
    error_message = "databricks_account_id must be a UUID (not an email) or null."
  }
}

variable "enable_vpn_gateway" {
  description = "Create the VPN gateway with point-to-site access. About 153 USD a month."
  type        = bool
  default     = false
}

variable "vpn_client_address_space" {
  description = "Addresses given to VPN clients. Must not overlap the hub, the spoke or the networks people connect from."
  type        = string
  default     = "172.16.200.0/24"

  validation {
    condition     = can(cidrnetmask(var.vpn_client_address_space))
    error_message = "vpn_client_address_space must be an IPv4 CIDR."
  }
}

variable "enable_dns_resolver" {
  description = "Create DNS Private Resolver, so VPN clients resolve the private endpoints. About 180 USD a month."
  type        = bool
  default     = false
}

variable "tags" {
  description = "Extra tags for every resource."
  type        = map(string)
  default     = {}
}

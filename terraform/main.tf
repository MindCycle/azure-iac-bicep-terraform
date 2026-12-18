# The same stack as ../bicep/main.bicep: App Service on Linux, Azure SQL in an
# elastic pool with Entra-only sign-in, Key Vault with RBAC, workspace-based
# Application Insights, an availability test and alerting.

data "azurerm_client_config" "current" {}

data "azurerm_resource_group" "this" {
  name = var.resource_group_name
}

locals {
  is_prod = var.environment == "prod"
  suffix  = "${var.app_name}-${var.environment}"
  # Key Vault names are global and at most 24 characters.
  key_vault_name = substr("kv-${var.app_name}-${var.environment}-${substr(sha1(data.azurerm_resource_group.this.id), 0, 8)}", 0, 24)
  tags = {
    app         = var.app_name
    environment = var.environment
    managedBy   = "terraform"
  }
}

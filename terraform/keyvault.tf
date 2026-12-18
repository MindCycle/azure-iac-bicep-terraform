resource "azurerm_key_vault" "this" {
  name                = local.key_vault_name
  location            = var.location
  resource_group_name = var.resource_group_name
  tenant_id           = data.azurerm_client_config.current.tenant_id
  sku_name            = "standard"

  rbac_authorization_enabled = true # access by Azure RBAC role, not access policies
  soft_delete_retention_days = 90
  purge_protection_enabled   = local.is_prod # can't be turned off once on

  public_network_access_enabled = true # private endpoints cost money; see README
  network_acls {
    default_action = "Allow"
    bypass         = "AzureServices"
  }

  lifecycle {
    prevent_destroy = true # holds secrets
  }

  tags = local.tags
}

# Built-in role: read secret values only.
resource "azurerm_role_assignment" "app_secrets" {
  scope                = azurerm_key_vault.this.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_linux_web_app.this.identity[0].principal_id
  principal_type       = "ServicePrincipal"
}

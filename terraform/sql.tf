resource "azurerm_mssql_server" "this" {
  name                = "sql-${local.suffix}"
  location            = var.location
  resource_group_name = var.resource_group_name
  version             = "12.0"
  minimum_tls_version = "1.2"

  public_network_access_enabled = true # limited to Azure services by the rule below; see README

  azuread_administrator {
    login_username              = var.sql_admin_group_name
    object_id                   = var.sql_admin_group_object_id
    tenant_id                   = data.azurerm_client_config.current.tenant_id
    azuread_authentication_only = true # no SQL logins or passwords at all
  }

  lifecycle {
    prevent_destroy = true # holds data
  }

  tags = local.tags
}

resource "azurerm_mssql_firewall_rule" "allow_azure" {
  name             = "AllowAzureServices"
  server_id        = azurerm_mssql_server.this.id
  start_ip_address = "0.0.0.0"
  end_ip_address   = "0.0.0.0"
}

# One elastic pool shares capacity across databases, which is cheaper than
# sizing each database for its own peak.
resource "azurerm_mssql_elasticpool" "this" {
  name                = "pool-${local.suffix}"
  location            = var.location
  resource_group_name = var.resource_group_name
  server_name         = azurerm_mssql_server.this.name
  max_size_gb         = local.is_prod ? 32 : 4.8828125

  sku {
    name     = local.is_prod ? "GP_Gen5" : "BasicPool"
    tier     = local.is_prod ? "GeneralPurpose" : "Basic"
    family   = local.is_prod ? "Gen5" : null
    capacity = local.is_prod ? 2 : 50
  }

  per_database_settings {
    min_capacity = 0
    max_capacity = local.is_prod ? 2 : 5
  }

  tags = local.tags
}

resource "azurerm_mssql_database" "this" {
  name            = "sqldb-${local.suffix}"
  server_id       = azurerm_mssql_server.this.id
  elastic_pool_id = azurerm_mssql_elasticpool.this.id
  tags            = local.tags

  lifecycle {
    prevent_destroy = true # holds data
  }
}

resource "azurerm_mssql_server_extended_auditing_policy" "this" {
  server_id              = azurerm_mssql_server.this.id
  log_monitoring_enabled = true
}

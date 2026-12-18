# Plan-only tests against a mocked azurerm provider: no Azure subscription,
# no credentials and no cost. They pin the security and sizing decisions.

mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id = "11111111-1111-1111-1111-111111111111"
    }
  }

  mock_data "azurerm_resource_group" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-inventory"
    }
  }
}

variables {
  app_name                  = "inventory"
  environment               = "dev"
  resource_group_name       = "rg-inventory"
  sql_admin_group_object_id = "22222222-2222-2222-2222-222222222222"
  sql_admin_group_name      = "sql-admins"
  alert_email               = "alerts@example.com"
}

run "web_app_is_locked_down" {
  command = plan

  assert {
    condition     = azurerm_linux_web_app.this.https_only
    error_message = "The web app must only serve HTTPS."
  }
  assert {
    condition     = azurerm_linux_web_app.this.site_config[0].minimum_tls_version == "1.2"
    error_message = "TLS 1.2 is the minimum."
  }
  assert {
    condition     = azurerm_linux_web_app.this.site_config[0].ftps_state == "Disabled"
    error_message = "FTP must be off."
  }
  assert {
    condition     = !azurerm_linux_web_app.this.ftp_publish_basic_authentication_enabled && !azurerm_linux_web_app.this.webdeploy_publish_basic_authentication_enabled
    error_message = "Basic-auth publishing must be off; deploy with Entra ID."
  }
  assert {
    condition     = azurerm_linux_web_app.this.identity[0].type == "SystemAssigned"
    error_message = "The app needs a managed identity to read Key Vault."
  }
  assert {
    condition     = azurerm_linux_web_app.this.site_config[0].health_check_path == "/health"
    error_message = "App Service health checks must use /health."
  }
}

run "secrets_and_data_use_entra_id" {
  command = plan

  assert {
    condition     = azurerm_key_vault.this.rbac_authorization_enabled
    error_message = "Key Vault must use Azure RBAC, not access policies."
  }
  assert {
    condition     = azurerm_role_assignment.app_secrets.role_definition_name == "Key Vault Secrets User"
    error_message = "The app should only be able to read secrets."
  }
  assert {
    condition     = azurerm_mssql_server.this.azuread_administrator[0].azuread_authentication_only
    error_message = "SQL must accept Entra ID sign-in only (no SQL passwords)."
  }
  assert {
    condition     = azurerm_mssql_server.this.minimum_tls_version == "1.2"
    error_message = "SQL must require TLS 1.2."
  }
  assert {
    condition     = !azurerm_application_insights.this.local_authentication_enabled
    error_message = "Application Insights ingestion must need Entra ID."
  }
  assert {
    condition     = length(local.key_vault_name) <= 24
    error_message = "Key Vault names are at most 24 characters."
  }
}

run "dev_is_sized_small" {
  command = plan

  assert {
    condition     = azurerm_service_plan.this.sku_name == "B1" && azurerm_service_plan.this.worker_count == 1
    error_message = "dev runs one B1 worker."
  }
  assert {
    condition     = !azurerm_linux_web_app.this.site_config[0].always_on
    error_message = "dev doesn't pay for Always On."
  }
  assert {
    condition     = azurerm_mssql_elasticpool.this.sku[0].name == "BasicPool"
    error_message = "dev uses a Basic elastic pool."
  }
  assert {
    condition     = !azurerm_key_vault.this.purge_protection_enabled
    error_message = "dev vaults can be purged."
  }
}

run "prod_is_resilient" {
  command = plan

  variables {
    environment = "prod"
  }

  assert {
    condition     = azurerm_service_plan.this.sku_name == "P0v3" && azurerm_service_plan.this.worker_count == 2
    error_message = "prod runs two P0v3 workers."
  }
  assert {
    condition     = azurerm_linux_web_app.this.site_config[0].always_on
    error_message = "prod keeps the app warm."
  }
  assert {
    condition     = azurerm_mssql_elasticpool.this.sku[0].name == "GP_Gen5"
    error_message = "prod uses a General Purpose pool."
  }
  assert {
    condition     = azurerm_key_vault.this.purge_protection_enabled
    error_message = "prod vaults are purge-protected."
  }
}

run "alerts_reach_someone" {
  command = plan

  assert {
    condition     = azurerm_monitor_metric_alert.availability.application_insights_web_test_location_availability_criteria[0].failed_location_count == 2
    error_message = "Alert when /health fails from 2 regions."
  }
  assert {
    condition     = length(azurerm_application_insights_standard_web_test.health.geo_locations) == 5
    error_message = "Test /health from five regions."
  }
  assert {
    condition     = azurerm_monitor_action_group.this.email_receiver[0].email_address == var.alert_email
    error_message = "Alerts are emailed to the on-call address."
  }
}

run "rejects_unknown_environment" {
  command = plan

  variables {
    environment = "test"
  }

  expect_failures = [var.environment]
}

run "rejects_long_app_name" {
  command = plan

  variables {
    app_name = "averyverylongname"
  }

  expect_failures = [var.app_name]
}

resource "azurerm_service_plan" "this" {
  name                = "asp-${local.suffix}"
  location            = var.location
  resource_group_name = var.resource_group_name
  os_type             = "Linux"
  sku_name            = local.is_prod ? "P0v3" : "B1"
  worker_count        = local.is_prod ? 2 : 1
  tags                = local.tags
}

resource "azurerm_linux_web_app" "this" {
  name                = "app-${local.suffix}"
  location            = var.location
  resource_group_name = var.resource_group_name
  service_plan_id     = azurerm_service_plan.this.id
  https_only          = true

  client_affinity_enabled = false
  # Basic auth for FTP and Kudu deploys is off: deploy with Entra ID (OIDC) instead.
  ftp_publish_basic_authentication_enabled       = false
  webdeploy_publish_basic_authentication_enabled = false

  identity {
    type = "SystemAssigned"
  }

  site_config {
    always_on           = local.is_prod
    http2_enabled       = true
    minimum_tls_version = "1.2"
    ftps_state          = "Disabled"
    health_check_path   = "/health"

    health_check_eviction_time_in_min = 5

    # Recycle the worker if it returns 10 or more 500s in 5 minutes.
    auto_heal_setting {
      trigger {
        status_code {
          status_code_range = "500"
          count             = 10
          interval          = "00:05:00"
        }
      }
      action {
        action_type                    = "Recycle"
        minimum_process_execution_time = "00:05:00"
      }
    }

    application_stack {
      dotnet_version = "10.0"
    }
  }

  logs {
    detailed_error_messages = true
    failed_request_tracing  = true
    http_logs {
      file_system {
        retention_in_days = 7
        retention_in_mb   = 35
      }
    }
  }

  app_settings = {
    APPLICATIONINSIGHTS_CONNECTION_STRING     = azurerm_application_insights.this.connection_string
    APPLICATIONINSIGHTS_AUTHENTICATION_STRING = "Authorization=AAD"
    KeyVault__Uri                             = azurerm_key_vault.this.vault_uri
  }

  tags = local.tags
}

# Standard availability test: GET /health from five regions every 5 minutes.
resource "azurerm_application_insights_standard_web_test" "health" {
  name                    = "avail-${local.suffix}"
  location                = var.location
  resource_group_name     = var.resource_group_name
  application_insights_id = azurerm_application_insights.this.id
  enabled                 = true
  frequency               = 300
  timeout                 = 30
  retry_enabled           = true
  geo_locations = [
    "emea-au-syd-edge",
    "apac-sg-sin-azr",
    "apac-hk-hkn-azr",
    "us-ca-sjc-azr",
    "emea-nl-ams-azr",
  ]

  request {
    url       = "https://${azurerm_linux_web_app.this.default_hostname}/health"
    http_verb = "GET"
  }

  validation_rules {
    expected_status_code        = 200
    ssl_check_enabled           = true
    ssl_cert_remaining_lifetime = 14
  }

  tags = local.tags
}

resource "azurerm_monitor_action_group" "this" {
  name                = "ag-${local.suffix}"
  resource_group_name = var.resource_group_name
  short_name          = substr(replace(local.suffix, "-", ""), 0, 12)

  email_receiver {
    name                    = "oncall"
    email_address           = var.alert_email
    use_common_alert_schema = true
  }

  tags = local.tags
}

resource "azurerm_monitor_metric_alert" "availability" {
  name                = "alert-availability-${local.suffix}"
  resource_group_name = var.resource_group_name
  scopes              = [azurerm_application_insights_standard_web_test.health.id, azurerm_application_insights.this.id]
  description         = "/health failing from 2 or more regions."
  severity            = 1
  frequency           = "PT1M"
  window_size         = "PT5M"

  application_insights_web_test_location_availability_criteria {
    web_test_id           = azurerm_application_insights_standard_web_test.health.id
    component_id          = azurerm_application_insights.this.id
    failed_location_count = 2
  }

  action {
    action_group_id = azurerm_monitor_action_group.this.id
  }

  tags = local.tags
}

resource "azurerm_monitor_metric_alert" "server_errors" {
  name                = "alert-5xx-${local.suffix}"
  resource_group_name = var.resource_group_name
  scopes              = [azurerm_linux_web_app.this.id]
  description         = "More than 10 server errors in 5 minutes."
  severity            = 2
  frequency           = "PT1M"
  window_size         = "PT5M"

  criteria {
    metric_namespace = "Microsoft.Web/sites"
    metric_name      = "Http5xx"
    aggregation      = "Total"
    operator         = "GreaterThan"
    threshold        = 10
  }

  action {
    action_group_id = azurerm_monitor_action_group.this.id
  }

  tags = local.tags
}

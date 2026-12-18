variable "app_name" {
  description = "Short name used in every resource name."
  type        = string

  validation {
    condition     = length(var.app_name) >= 3 && length(var.app_name) <= 12
    error_message = "app_name must be 3 to 12 characters."
  }
}

variable "environment" {
  type = string

  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment must be dev or prod."
  }
}

variable "resource_group_name" {
  description = "Existing resource group to deploy into."
  type        = string
}

variable "location" {
  type    = string
  default = "australiaeast"
}

variable "sql_admin_group_object_id" {
  description = "Object ID of the Entra ID group that administers the SQL server."
  type        = string
}

variable "sql_admin_group_name" {
  description = "Display name of that group."
  type        = string
}

variable "alert_email" {
  description = "Where alerts are emailed."
  type        = string
}

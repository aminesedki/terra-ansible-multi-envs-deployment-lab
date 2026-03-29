resource "azurerm_resource_group" "rg" {
  name     = "rg-iac-${var.environment_name}"
  location = var.primary_location
}

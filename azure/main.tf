locals {
  name_prefix = "${var.project_name}-${var.environment}"
}

resource "azurerm_resource_group" "main" {
  name     = "${local.name_prefix}-rg"
  location = var.location
}

module "networking" {
  source = "./modules/networking"

  name_prefix          = local.name_prefix
  location             = azurerm_resource_group.main.location
  resource_group_name  = azurerm_resource_group.main.name
  vnet_cidr            = var.vnet_cidr
  public_subnet_cidr   = var.public_subnet_cidr
  private_subnet_cidr  = var.private_subnet_cidr
  database_subnet_cidr = var.database_subnet_cidr
  public_nsg_id        = module.security.public_nsg_id
  private_nsg_id       = module.security.private_nsg_id
  database_nsg_id      = module.security.database_nsg_id
}

module "security" {
  source = "./modules/security"

  name_prefix          = local.name_prefix
  location             = azurerm_resource_group.main.location
  resource_group_name  = azurerm_resource_group.main.name
  database_subnet_cidr = var.database_subnet_cidr
}

module "compute" {
  source = "./modules/compute"

  name_prefix         = local.name_prefix
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  private_subnet_id   = module.networking.private_subnet_id
  vm_size             = var.vm_size
}

module "database" {
  source = "./modules/database"

  name_prefix             = local.name_prefix
  location                = azurerm_resource_group.main.location
  resource_group_name     = azurerm_resource_group.main.name
  vnet_id                 = module.networking.vnet_id
  database_subnet_id      = module.networking.database_subnet_id
  database_sku            = var.database_sku
  database_admin_username = var.database_admin_username
}

module "monitoring" {
  source = "./modules/monitoring"

  name_prefix         = local.name_prefix
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  database_id         = module.database.database_id
  alarm_email         = var.alarm_email
}

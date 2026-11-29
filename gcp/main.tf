locals {
  name_prefix = "${var.name_prefix}-${var.environment}"
}

module "networking" {
  source = "./modules/networking"

  name_prefix         = local.name_prefix
  region              = var.region
  public_subnet_cidr  = var.public_subnet_cidr
  private_subnet_cidr = var.private_subnet_cidr
}

module "security" {
  source = "./modules/security"

  name_prefix         = local.name_prefix
  network_name        = module.networking.network_name
  public_subnet_cidr  = var.public_subnet_cidr
  private_subnet_cidr = var.private_subnet_cidr
}

module "compute" {
  source = "./modules/compute"

  project_id        = var.project_id
  name_prefix       = local.name_prefix
  region            = var.region
  machine_type      = var.machine_type
  private_subnet_id = module.networking.private_subnet_id
}

module "database" {
  source = "./modules/database"

  project_id              = var.project_id
  name_prefix             = local.name_prefix
  region                  = var.region
  database_tier           = var.database_tier
  database_admin_username = var.database_admin_username
  database_network_cidr   = var.database_network_cidr
  network_id              = module.networking.network_id
}

module "monitoring" {
  source = "./modules/monitoring"

  name_prefix = local.name_prefix
  project_id  = var.project_id
  region      = var.region
  alarm_email = var.alarm_email
}

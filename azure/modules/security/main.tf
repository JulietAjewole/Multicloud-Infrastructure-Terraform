resource "azurerm_network_security_group" "public" {
  name                = "${var.name_prefix}-public-nsg"
  location            = var.location
  resource_group_name = var.resource_group_name
}

resource "azurerm_network_security_group" "private" {
  name                = "${var.name_prefix}-private-nsg"
  location            = var.location
  resource_group_name = var.resource_group_name

  security_rule {
    name                       = "AllowLoadBalancerToApp"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_address_prefix      = "AzureLoadBalancer"
    source_port_range          = "*"
    destination_port_range     = "8080"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "AllowPostgresOutbound"
    priority                   = 100
    direction                  = "Outbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "5432"
    source_address_prefix      = "*"
    destination_address_prefix = var.database_subnet_cidr
  }
}

resource "azurerm_network_security_group" "database" {
  name                = "${var.name_prefix}-database-nsg"
  location            = var.location
  resource_group_name = var.resource_group_name
}

output "public_nsg_id" {
  value = azurerm_network_security_group.public.id
}

output "private_nsg_id" {
  value = azurerm_network_security_group.private.id
}

output "database_nsg_id" {
  value = azurerm_network_security_group.database.id
}

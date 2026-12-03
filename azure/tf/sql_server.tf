# ----------------------------------------------------------------------------------------------------------------------
# Optional Azure SQL Server + Database for testing (e.g. Lakehouse Federation, JDBC reads, Lakeflow Connect).
# Disabled by default. Enable with:
#
#   sql_server = {
#     enabled = true
#   }
#
# Defaults are intentionally low-spec (Basic SKU, 2 GB, locally-redundant backups). The server is private-only and is
# reachable from:
#   - Classic compute: via a private endpoint in the spoke privatelink subnet + privatelink.database.windows.net DNS zone
#   - Serverless compute: via an NCC private endpoint rule (auto-approved), if sql_server.create_ncc_private_endpoint
# ----------------------------------------------------------------------------------------------------------------------

locals {
  sql_enabled = var.sql_server.enabled

  # Azure SQL server names: 1-63 chars, lowercase letters, digits and hyphens, globally unique.
  sql_sanitized_suffix = replace(lower(var.resource_suffix), "/[^a-z0-9-]/", "")
  sql_server_name = coalesce(
    var.sql_server.server_name,
    "sql-${substr(local.sql_sanitized_suffix, 0, 48)}-${try(random_string.sql_server_entropy[0].result, "")}",
  )

  sql_spoke_vnet_id = var.create_workspace_vnet ? module.spoke_network[0].vnet_id : var.existing_workspace_vnet.network_configuration.virtual_network_id
  sql_allow_public  = length(var.sql_server.allowed_public_ip_ranges) > 0
}

resource "random_string" "sql_server_entropy" {
  count = local.sql_enabled ? 1 : 0

  length  = 6
  lower   = true
  numeric = true
  special = false
  upper   = false
}

resource "random_password" "sql_admin" {
  count = local.sql_enabled ? 1 : 0

  length           = 24
  min_lower        = 2
  min_upper        = 2
  min_numeric      = 2
  min_special      = 2
  override_special = "!#%*-_+="
}

resource "azurerm_mssql_server" "test" {
  count = local.sql_enabled ? 1 : 0

  name                          = local.sql_server_name
  resource_group_name           = local.resource_group_name
  location                      = var.location
  version                       = "12.0"
  administrator_login           = var.sql_server.admin_login
  administrator_login_password  = random_password.sql_admin[0].result
  minimum_tls_version           = "1.2"
  public_network_access_enabled = local.sql_allow_public

  # Make the Terraform principal the Entra ID admin so it can grant access to other identities.
  azuread_administrator {
    login_username              = "sra-provisioner"
    object_id                   = data.azurerm_client_config.current.object_id
    tenant_id                   = data.azurerm_client_config.current.tenant_id
    azuread_authentication_only = false
  }

  tags = var.tags
}

resource "azurerm_mssql_database" "test" {
  count = local.sql_enabled ? 1 : 0

  name                 = var.sql_server.database_name
  server_id            = azurerm_mssql_server.test[0].id
  sku_name             = var.sql_server.sku_name
  max_size_gb          = var.sql_server.max_size_gb
  collation            = "SQL_Latin1_General_CP1_CI_AS"
  zone_redundant       = false
  storage_account_type = "Local"

  # Populate with the AdventureWorksLT sample schema so there is data to query right away.
  sample_name = var.sql_server.load_sample_data ? "AdventureWorksLT" : null

  # Only applies to serverless SKUs (e.g. GP_S_Gen5_1); ignored by provisioned SKUs like Basic.
  auto_pause_delay_in_minutes = startswith(var.sql_server.sku_name, "GP_S_") ? 60 : null
  min_capacity                = startswith(var.sql_server.sku_name, "GP_S_") ? 0.5 : null

  tags = var.tags
}

# Optional public firewall rules (e.g. to reach the DB from your laptop). Leave empty to keep the server private-only.
resource "azurerm_mssql_firewall_rule" "test" {
  for_each = local.sql_enabled ? var.sql_server.allowed_public_ip_ranges : {}

  name             = each.key
  server_id        = azurerm_mssql_server.test[0].id
  start_ip_address = each.value.start_ip_address
  end_ip_address   = each.value.end_ip_address
}

# ----------------------------------------------------------------------------------------------------------------------
# Classic compute connectivity: private endpoint + private DNS in the spoke VNet

resource "azurerm_private_dns_zone" "sql" {
  count = local.sql_enabled ? 1 : 0

  name                = "privatelink.database.windows.net"
  resource_group_name = local.resource_group_name
  tags                = var.tags
}

resource "azurerm_private_dns_zone_virtual_network_link" "sql" {
  count = local.sql_enabled ? 1 : 0

  name                  = "sql-vnetlink-spoke"
  resource_group_name   = local.resource_group_name
  private_dns_zone_name = azurerm_private_dns_zone.sql[0].name
  virtual_network_id    = local.sql_spoke_vnet_id
  tags                  = var.tags
}

resource "azurerm_private_endpoint" "sql" {
  count = local.sql_enabled ? 1 : 0

  name                = "pe-${local.sql_server_name}"
  location            = var.location
  resource_group_name = local.resource_group_name
  subnet_id           = module.spoke_workspace.subnet_ids.privatelink

  private_service_connection {
    name                           = "psc-${local.sql_server_name}"
    private_connection_resource_id = azurerm_mssql_server.test[0].id
    is_manual_connection           = false
    subresource_names              = ["sqlServer"]
  }

  private_dns_zone_group {
    name                 = "sql-dns-zone-group"
    private_dns_zone_ids = [azurerm_private_dns_zone.sql[0].id]
  }

  tags = var.tags
}

# ----------------------------------------------------------------------------------------------------------------------
# Serverless compute connectivity: NCC private endpoint rule, auto-approved on the SQL server

module "sql_ncc_private_endpoint" {
  source = "./modules/self-approving-pe"
  count  = local.sql_enabled && var.sql_server.create_ncc_private_endpoint ? 1 : 0

  databricks_account_id            = var.databricks_account_id
  group_id                         = "sqlServer"
  network_connectivity_config_id   = module.spoke_workspace.ncc_id
  network_connectivity_config_name = coalesce(module.spoke_workspace.ncc_name, "")
  resource_id                      = azurerm_mssql_server.test[0].id
  data_api_type                    = "Microsoft.Sql/servers@2021-11-01"
  update_api_type                  = "Microsoft.Sql/servers/privateEndpointConnections@2021-11-01"
}

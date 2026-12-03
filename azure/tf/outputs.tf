output "hub_network_subnets" {
  description = "Subnets created in the hub network"
  value       = var.create_hub ? module.hub[0].network_cidr_blocks : null
}

output "hub_resource_group_name" {
  description = "Name of created hub resource group"
  value       = var.create_hub ? azurerm_resource_group.hub[0].name : null
}

output "hub_workspace_info" {
  description = "URLs for the one (or more) deployed Databricks Workspaces"
  value       = var.create_hub ? [azurerm_resource_group.hub[0].name, module.webauth_workspace[0].workspace_url] : null
}

output "spoke_workspace_info" {
  description = "Information for the deployed spoke Databricks Workspace"
  value = {
    resource_group_name = module.spoke_workspace.resource_group_name
    workspace_url       = module.spoke_workspace.workspace_url
    workspace_id        = module.spoke_workspace.workspace_id
  }
}

output "spoke_workspace_catalog" {
  description = "Name of the catalog created for the spoke workspace"
  value       = module.spoke_catalog.catalog_name
}

output "test_sql_server" {
  description = "Connection details for the optional test SQL Server (null if disabled)"
  value = var.sql_server.enabled ? {
    fqdn          = azurerm_mssql_server.test[0].fully_qualified_domain_name
    database_name = azurerm_mssql_database.test[0].name
    admin_login   = azurerm_mssql_server.test[0].administrator_login
    jdbc_url      = "jdbc:sqlserver://${azurerm_mssql_server.test[0].fully_qualified_domain_name}:1433;database=${azurerm_mssql_database.test[0].name};encrypt=true;trustServerCertificate=false;loginTimeout=30;"
    private_ip    = azurerm_private_endpoint.sql[0].private_service_connection[0].private_ip_address
  } : null
}

output "test_sql_admin_password" {
  description = "Admin password for the optional test SQL Server. Read with: terraform output -raw test_sql_admin_password"
  value       = var.sql_server.enabled ? random_password.sql_admin[0].result : null
  sensitive   = true
}

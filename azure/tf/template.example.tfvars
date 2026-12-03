databricks_account_id = "00000000-0000-0000-0000-000000000000"
hub_resource_suffix   = "srahub"
hub_vnet_cidr         = "10.0.0.0/22"
location              = "westus2"
resource_suffix       = "spoke"
tags = {
  Owner = "john.smith@company.com"
}
workspace_vnet = {
  cidr = "10.0.4.0/22"
}

subscription_id = "ffffffff-ffff-ffff-ffff-ffffffffffff"

# catalog_storage_container_name = "unitycatalog"

# UC root storage account name is derived from resource_suffix (hyphens stripped) + a 16-char random suffix (see spoke.tf).

# Network mode: create_workspace_vnet defaults to true for SRA-managed network
# create_workspace_vnet = true

# Optional: Disable customer-managed keys if needed (defaults to enabled)
# cmk_enabled = false

# Optional: Enhanced security compliance
# workspace_security_compliance = {
#   automatic_cluster_update_enabled      = true
#   compliance_security_profile_enabled   = true
#   compliance_security_profile_standards = ["NONE"]
#   enhanced_security_monitoring_enabled  = true
# }

# Optional low-spec Azure SQL Server for testing (see sql_server.tf). Private-only by default.
# sql_server = {
#   enabled                     = true
#   server_name                 = "<globally-unique-name>" # optional, defaults to sql-<resource_suffix>-<random>
#   admin_login                 = "sqladmin"
#   database_name               = "testdb"
#   sku_name                    = "Basic"                  # or "GP_S_Gen5_1" for serverless with auto-pause
#   max_size_gb                 = 2
#   load_sample_data            = true                     # AdventureWorksLT sample data
#   create_ncc_private_endpoint = true                     # private access from serverless compute
#   allowed_public_ip_ranges = {                           # setting any range turns on public access
#     my_laptop = { start_ip_address = "<your-public-ip>", end_ip_address = "<your-public-ip>" }
#   }
# }

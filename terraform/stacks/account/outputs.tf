output "role_names" {
  description = "Functional roles managed by Terraform."
  value       = module.rbac.role_names
}

output "warehouse_name" {
  description = "Shared warehouse."
  value       = module.warehouse.name
}

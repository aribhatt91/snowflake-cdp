variable "warehouse_name" {
  description = "Shared warehouse name."
  type        = string
  default     = "COMPUTE_WH"
}

variable "warehouse_size" {
  description = "Shared warehouse size."
  type        = string
  default     = "XSMALL"
}

variable "warehouse_auto_suspend_seconds" {
  description = "Auto-suspend for the shared warehouse. 0_account/02. create_warehouses.sql uses 60."
  type        = number
  default     = 60
}

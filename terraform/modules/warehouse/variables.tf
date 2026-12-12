variable "name" {
  description = "Warehouse name."
  type        = string
}

variable "size" {
  description = "Warehouse size."
  type        = string
  default     = "XSMALL"

  validation {
    condition     = contains(["XSMALL", "SMALL", "MEDIUM", "LARGE", "XLARGE", "XXLARGE", "XXXLARGE", "X4LARGE", "X5LARGE", "X6LARGE"], var.size)
    error_message = "size must be a valid Snowflake warehouse size, e.g. XSMALL, SMALL, MEDIUM."
  }
}

variable "auto_suspend_seconds" {
  description = "Seconds of inactivity before the warehouse suspends. Low values save credits."
  type        = number
  default     = 60

  validation {
    condition     = var.auto_suspend_seconds >= 60
    error_message = "auto_suspend_seconds should be at least 60; lower values rarely save money and add resume latency."
  }
}

variable "comment" {
  description = "Warehouse comment."
  type        = string
  default     = null
}

variable "role_privileges" {
  description = "Warehouse privileges per role, e.g. { CDP_ADMIN = [\"USAGE\", \"OPERATE\", \"MONITOR\", \"MODIFY\"] }."
  type        = map(list(string))
  default     = {}
}

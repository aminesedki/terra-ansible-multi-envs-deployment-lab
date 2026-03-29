variable "environment_name" {
  type = string

  validation {
    condition     = contains(["dev", "prod"], var.environment_name)
    error_message = "environment must be dev or prod."
  }
}

variable "primary_location" {
  type    = string
  default = "westeurope"
}

variable "vm_count" {
  type = number
}

variable "vm_size" {
  type = string
}

variable "admin_username" {
  type    = string
  default = "ubuntu"
}


variable "address_space" {
  type = string
}

variable "subnet_prefix" {
  type = string
}

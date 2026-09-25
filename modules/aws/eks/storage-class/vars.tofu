variable "name" {
  description = "Name of the StorageClass. PVCs select it with storageClassName."
  type        = string
  default     = "gp3"
}

variable "is_default" {
  description = "Make this the cluster's default StorageClass. Only one class should be the default."
  type        = bool
  default     = true
}

variable "volume_type" {
  description = "EBS volume type (gp3, gp2, io1, io2, st1, sc1)."
  type        = string
  default     = "gp3"
}

variable "reclaim_policy" {
  description = "What happens to the EBS volume when its PVC is deleted: \"Delete\" or \"Retain\"."
  type        = string
  default     = "Delete"

  validation {
    condition     = contains(["Delete", "Retain"], var.reclaim_policy)
    error_message = "reclaim_policy must be \"Delete\" or \"Retain\"."
  }
}

variable "proxmox_pve_node_name" {
  type    = string
  default = "pve"
}

variable "proxmox_pve_node_address" {
  type = string
  default = "192.168.122.157"
}

variable "proxmox_pve_username" {
  type = string
  default = "root@pam"
}

variable "proxmox_pve_password" {
  type = string
  default = ""
}

variable "proxmox_pve_api_token" {
  type = string
  default = "terraform-prov@pve!mytoken=abc123"
}

variable "talos_version" {
  type = string
  default = "1.15.0"
  validation {
    condition     = can(regex("^\\d+(\\.\\d+)+", var.talos_version))
    error_message = "Must be a version number."
  }
}

variable "kubernetes_version" {
  type = string
  default = "1.38.0"
  validation {
    condition     = can(regex("^\\d+(\\.\\d+)+", var.kubernetes_version))
    error_message = "Must be a version number."
  }
}

variable "cluster_name" {
  description = "K8s cluster name"
  type        = string
  default     = "k8s-dev"
}

variable "cluster_vip" {
  description = "The virtual IP (VIP) address of the Kubernetes API server. Ensure it is synchronized with the 'cluster_endpoint' variable."
  type        = string
  default     = "172.16.1.9"
}

variable "cluster_endpoint" {
  description = "The virtual IP (VIP) endpoint of the Kubernetes API server. Ensure it is synchronized with the 'cluster_vip' variable."
  type        = string
  default     = "https://172.16.1.9:6443"
}

variable "cluster_node_network_gateway" {
  description = "The IP network gateway of the cluster nodes"
  type        = string
  default     = "172.16.0.1"
}

variable "cluster_nameserver_ip" {
  description = "The IP address of the DNS server for the cluster"
  type        = string
  default     = "172.16.0.153"
}  

variable "cluster_node_network" {
  description = "The IP network of the cluster nodes"
  type        = string
  default     = "172.16.0.0/16"
}

variable "cluster_node_network_first_controller_hostnum" {
  description = "The hostnum of the first controller host"
  type        = number
  default     = 266
}

variable "cluster_node_network_first_worker_hostnum" {
  description = "The hostnum of the first worker host"
  type        = number
  default     = 276
}

variable "cluster_node_network_load_balancer_first_hostnum" {
  description = "The hostnum of the first load balancer host"
  type        = number
  default     = 356
}

variable "cluster_node_network_load_balancer_last_hostnum" {
  description = "The hostnum of the last load balancer host"
  type        = number
  default     = 456
}

variable "ingress_domain" {
  description = "the DNS domain of the ingress resources"
  type        = string
  default     = "homelab.services"
}

variable "controller_count" {
  type    = number
  default = 1
  validation {
    condition     = var.controller_count >= 1
    error_message = "Must be 1 or more."
  }
}

variable "controller_cpu_cores" {
  type    = number
  default = 2
}

variable "controller_memory_dedicated" {
  type    = number
  default = 3 * 1024
}

variable "worker_count" {
  type    = number
  default = 1
  validation {
    condition     = var.worker_count >= 1
    error_message = "Must be 1 or more."
  }
}

variable "worker_cpu_cores" {
  type    = number
  default = 4
}

variable "worker_memory_dedicated" {
  type    = number
  default = 10 * 1024
}

variable "prefix" {
  type    = string
  default = "vm-k8s-dev-talos"
}

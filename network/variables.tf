variable "proxmox_pve_node_name" {
  type    = string
  default = "pve"
}

variable "proxmox_pve_node_address" {
  type    = string
  default = "192.168.122.157"
}

variable "proxmox_pve_username" {
  type    = string
  default = "root@pam"
}

variable "proxmox_pve_password" {
  type    = string
  default = ""
}

variable "lxc_template" { default = "local:vztmpl/debian-13-standard_13.6-1_amd64.tar.zst" }

variable "techitium_ip" { default = "172.16.0.153/16" }
variable "k8s_network_cloudflared_ip" { default = "172.16.0.154/16" }
variable "k8s_network_gateway" { default = "172.16.0.1" }

variable "cloudflared_ip" { default = "192.168.122.21/24" }
variable "gateway" { default = "192.168.122.1" }

variable "cloudflared_key" {
  type      = string
  sensitive = true
}

variable "storage" { default = "local" }

variable "ssh_public_keys" {
  type      = string
  sensitive = true
}

variable "ssh_private_key" {
  type      = string
  sensitive = true
}
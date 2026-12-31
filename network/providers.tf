terraform {
  required_version = "1.17.3"
  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "0.127.0"
    }
    null = {
      source  = "hashicorp/null"
      version = "3.2.2"
    }
  }

}

provider "proxmox" {
  tmp_dir = "tmp"
  endpoint = "https://${var.proxmox_pve_node_address}:8006"
  username  = var.proxmox_pve_username
  password  = var.proxmox_pve_password
  insecure = true

  ssh {
    agent = true
    node {
      name    = var.proxmox_pve_node_name
      address = var.proxmox_pve_node_address
    }
  }
}

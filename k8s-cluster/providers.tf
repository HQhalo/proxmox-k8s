terraform {
  required_version = "1.17.3"
  required_providers {
    random = {
      source  = "hashicorp/random"
      version = "3.9.1"
    }
    cloudinit = {
      source  = "hashicorp/cloudinit"
      version = "2.4.1"
    }
    proxmox = {
      source  = "bpg/proxmox"
      version = "0.127.0"
    }
    talos = {
      source  = "siderolabs/talos"
      version = "0.12.0"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "3.3.0"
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

provider "talos" {
}
resource "proxmox_virtual_environment_container" "technitium" {
  node_name    = var.proxmox_pve_node_name
  unprivileged = true

  cpu {
    cores = 1
  }

  memory {
    dedicated = 512
    swap      = 0
  }

  disk {
    datastore_id = var.storage
    size         = 2
  }

  operating_system {
    template_file_id = var.lxc_template
    type             = "debian"
  }

  initialization {
    hostname = "technitiumdns-${var.techitium_ip}"

    ip_config {
      ipv4 {
        address = var.techitium_ip
        gateway = var.gateway
      }
    }

    user_account {
      keys = [base64decode(var.ssh_public_keys)]
    }
  }

  network_interface {
    name   = "eth0"
    bridge = "vmbr1"
  }

  features {
    nesting = true
  }

  started       = true
  start_on_boot = true

  provisioner "remote-exec" {
    inline = [
      "apt-get update -y",
      "apt install -y curl",
      "curl -sSL https://download.technitium.com/dns/install.sh | bash"
    ]
    connection {
      type        = "ssh"
      port        = 22
      host        = split("/", var.techitium_ip)[0]
      user        = "root"
      private_key = base64decode(var.ssh_private_key)
    }
  }
}

resource "proxmox_virtual_environment_container" "cloudflared" {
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
    hostname = "cloudflared"

    dns {
      servers = [split("/", var.techitium_ip)[0], "1.1.1.1"]
    }

    ip_config {
      ipv4 {
        address = var.cloudflared_ip
        gateway = var.gateway
      }
    }

    ip_config {
      ipv4 {
        address = var.k8s_network_cloudflared_ip
        gateway = var.k8s_network_gateway
      }
    }

    user_account {
      keys = [base64decode(var.ssh_public_keys)]
    }
  }

  network_interface {
    name   = "eth0"
    bridge = "vmbr0"
  }

  network_interface {
    name   = "eth1"
    bridge = "vmbr1"
  }

  features {
    nesting = true
  }

  started       = true
  start_on_boot = true

  provisioner "remote-exec" {
    inline = [
      "apt-get update -y && apt-get install -y curl supervisor",
      "mkdir -p --mode=0755 /usr/share/keyrings",
      "curl -fsSL https://pkg.cloudflare.com/cloudflare-main.gpg | tee /usr/share/keyrings/cloudflare-main.gpg >/dev/null",
      "echo 'deb [signed-by=/usr/share/keyrings/cloudflare-main.gpg] https://pkg.cloudflare.com/cloudflared any main' | tee /etc/apt/sources.list.d/cloudflared.list",
      "apt-get update && sudo apt-get install cloudflared",
      "cloudflared service install ${var.cloudflared_key}",
    ]
  }

  connection {
    type        = "ssh"
    port        = 22
    host        = split("/", var.cloudflared_ip)[0]
    user        = "root"
    private_key = base64decode(var.ssh_private_key)
  }
}

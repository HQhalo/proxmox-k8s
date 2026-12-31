locals {
  controller_nodes = [
    for i in range(var.controller_count) : {
      name = "ip-${replace(cidrhost(var.cluster_node_network, var.cluster_node_network_first_controller_hostnum + i), ".","-")}-cp${i}"
      address = cidrhost(var.cluster_node_network, var.cluster_node_network_first_controller_hostnum + i)
    }
  ]
  worker_nodes = [
    for i in range(var.worker_count) : {
      name    = "ip-${replace(cidrhost(var.cluster_node_network, var.cluster_node_network_first_worker_hostnum + i), ".","-")}-worker${i}"
      address = cidrhost(var.cluster_node_network, var.cluster_node_network_first_worker_hostnum + i)
    }
  ]
  kube_prism_port = 7445
  common_machine_config = {
    machine = {
      kernel = {
        modules = [
          {
            name = "drbd"
            parameters = [
              "usermode_helper=disabled",
            ]
          },
          {
            name = "drbd_transport_tcp"
          },
        ]
      }
    }
  }
  common_config_patches = [
    yamlencode({
      apiVersion = "v1alpha1"
      kind       = "ResolverConfig"
      nameservers = [
        {
          address = var.cluster_nameserver_ip
        },
      ]
      hostDNS = {
        enabled              = true
        forwardKubeDNSToHost = true
      }
    }),
    yamlencode({
      apiVersion = "v1alpha1"
      kind       = "KubeNetworkConfig"
      dnsDomain  = "${var.cluster_name}.local"
    }),
    yamlencode({
      apiVersion = "v1alpha1"
      kind       = "KubePrismConfig"
      port       = local.kube_prism_port
    }),
    yamlencode({
      apiVersion = "v1alpha1"
      kind       = "KubeFlannelCNIConfig"
      "$patch"   = "delete"
    }),
    yamlencode({
      apiVersion = "v1alpha1"
      kind       = "DiscoveryServiceConfig"
      name       = "default"
      "$patch"   = "delete"
    }),
  ]
}

resource "talos_machine_secrets" "talos" {
  talos_version = "v${var.talos_version}"
}

data "talos_machine_configuration" "controller" {
  cluster_name       = var.cluster_name
  cluster_endpoint   = var.cluster_endpoint
  machine_secrets    = talos_machine_secrets.talos.machine_secrets
  machine_type       = "controlplane"
  talos_version      = "v${var.talos_version}"
  kubernetes_version = var.kubernetes_version
  examples           = false
  docs               = false
  config_patches = concat(
    [yamlencode(local.common_machine_config)],
    local.common_config_patches,
    [
      yamlencode({
        apiVersion = "v1alpha1"
        kind       = "KubeProxyConfig"
        enabled    = false
      }),
      yamlencode({
        machine = {
          network = {
            interfaces = [
              {
                interface = "eth0"
                vip = {
                  ip = var.cluster_vip
                }
              }
            ]
          },
        }
      }),
      yamlencode({
        cluster = {
          inlineManifests = [
            {
              name = "cilium"
              contents = join("---\n", [
                data.helm_template.cilium.manifest,
                "# Source cilium.tf\n${local.cilium_external_lb_manifest}",
              ])
            },
          ],
        },
      }),
    ],
  )
}

data "talos_machine_configuration" "worker" {
  cluster_name       = var.cluster_name
  cluster_endpoint   = var.cluster_endpoint
  machine_secrets    = talos_machine_secrets.talos.machine_secrets
  machine_type       = "worker"
  talos_version      = "v${var.talos_version}"
  kubernetes_version = var.kubernetes_version
  examples           = false
  docs               = false
  config_patches = concat(
    [yamlencode(local.common_machine_config)],
    local.common_config_patches,
  )
}

data "talos_client_configuration" "talos" {
  cluster_name         = var.cluster_name
  client_configuration = talos_machine_secrets.talos.client_configuration
  endpoints            = [for node in local.controller_nodes : node.address]
}

resource "talos_cluster_kubeconfig" "talos" {
  client_configuration = talos_machine_secrets.talos.client_configuration
  endpoint             = local.controller_nodes[0].address
  node                 = local.controller_nodes[0].address
  depends_on = [
    talos_machine_bootstrap.talos,
  ]
}

resource "talos_machine_configuration_apply" "controller" {
  count                       = var.controller_count
  client_configuration        = talos_machine_secrets.talos.client_configuration
  machine_configuration_input = data.talos_machine_configuration.controller.machine_configuration
  endpoint                    = local.controller_nodes[count.index].address
  node                        = local.controller_nodes[count.index].address
  config_patches = [
    yamlencode({
      apiVersion = "v1alpha1"
      kind       = "HostnameConfig"
      hostname   = local.controller_nodes[count.index].name
      auto       = "off"
    }),
  ]
  depends_on = [
    proxmox_virtual_environment_vm.controller,
  ]
}

resource "talos_machine_configuration_apply" "worker" {
  count                       = var.worker_count
  client_configuration        = talos_machine_secrets.talos.client_configuration
  machine_configuration_input = data.talos_machine_configuration.worker.machine_configuration
  endpoint                    = local.worker_nodes[count.index].address
  node                        = local.worker_nodes[count.index].address
  config_patches = [
    yamlencode({
      apiVersion = "v1alpha1"
      kind       = "HostnameConfig"
      hostname   = local.worker_nodes[count.index].name
      auto       = "off"
    }),
  ]
  depends_on = [
    proxmox_virtual_environment_vm.worker,
  ]
}

resource "talos_machine_bootstrap" "talos" {
  client_configuration = talos_machine_secrets.talos.client_configuration
  endpoint             = local.controller_nodes[0].address
  node                 = local.controller_nodes[0].address
  depends_on = [
    talos_machine_configuration_apply.controller,
  ]
}

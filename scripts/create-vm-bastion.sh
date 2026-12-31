
#!/usr/bin/env bash

set -Eeuo pipefail

# ==========================================
# Default configuration
# ==========================================

DF_UBUNTU_VER="26.04"
DF_VM_ID="201"
DF_VM_NAME="bastion"
DF_VM_CORES="2"
DF_VM_MEMORY="2048"
DF_VM_DISK_SIZE="8G"
DF_VM_BRIDGE="vmbr0"
DF_VM_USERNAME="ubuntu"
DF_VM_STORAGE=""
DF_SSH_PUBLIC_KEY="$HOME/.ssh/id_rsa.pub"

ISO_PATH="/var/lib/vz/template/iso"
SCRIPT_TMP_PATH="/tmp/proxmox-create-vm"

# ==========================================
# Helpers
# ==========================================

cleanup() {
    echo "Cleaning up..."
    rm -rf "$SCRIPT_TMP_PATH"
}

error_handler() {
    local exit_code=$?
    echo "Error: Script failed with exit code $exit_code" >&2
    exit "$exit_code"
}

trap error_handler ERR
trap cleanup EXIT

install_package() {
    if ! dpkg -s "$1" &>/dev/null; then
        echo "Installing $1..."
        apt-get update
        apt-get install -y "$1"
    fi
}

# ==========================================
# User input
# ==========================================

read -rp "Ubuntu version [${DF_UBUNTU_VER}]: " UBUNTU_VER
UBUNTU_VER="${UBUNTU_VER:-$DF_UBUNTU_VER}"

read -rp "VM ID [${DF_VM_ID}]: " VM_ID
VM_ID="${VM_ID:-$DF_VM_ID}"

read -rp "VM name [${DF_VM_NAME}]: " VM_NAME
VM_NAME="${VM_NAME:-$DF_VM_NAME}"

read -rp "CPU cores [${DF_VM_CORES}]: " VM_CORES
VM_CORES="${VM_CORES:-$DF_VM_CORES}"

read -rp "Memory MB [${DF_VM_MEMORY}]: " VM_MEMORY
VM_MEMORY="${VM_MEMORY:-$DF_VM_MEMORY}"

read -rp "Disk size [${DF_VM_DISK_SIZE}]: " VM_DISK_SIZE
VM_DISK_SIZE="${VM_DISK_SIZE:-$DF_VM_DISK_SIZE}"

read -rp "Network bridge [${DF_VM_BRIDGE}]: " VM_BRIDGE
VM_BRIDGE="${VM_BRIDGE:-$DF_VM_BRIDGE}"

read -rp "Cloud-init username [${DF_VM_USERNAME}]: " VM_USERNAME
VM_USERNAME="${VM_USERNAME:-$DF_VM_USERNAME}"

# ==========================================
# Storage selection
# ==========================================

mapfile -t STORAGES < <(
    pvesm status | awk 'NR > 1 && $3 == "active" {print $1}'
)

echo ""
echo "Available storages:"

for i in "${!STORAGES[@]}"; do
    echo "  $i: ${STORAGES[$i]}"
done

read -rp "Select storage index [0]: " STORAGE_INDEX
STORAGE_INDEX="${STORAGE_INDEX:-0}"

if [[ ! "$STORAGE_INDEX" =~ ^[0-9]+$ ]] ||
   (( STORAGE_INDEX >= ${#STORAGES[@]} )); then
    echo "Invalid storage index"
    exit 1
fi

VM_STORAGE="${STORAGES[$STORAGE_INDEX]}"

# ==========================================
# SSH key
# ==========================================

read -rp "SSH public key path [${DF_SSH_PUBLIC_KEY}]: " SSH_PUBLIC_KEY
SSH_PUBLIC_KEY="${SSH_PUBLIC_KEY:-$DF_SSH_PUBLIC_KEY}"

if [[ ! -f "$SSH_PUBLIC_KEY" ]]; then
    echo "SSH public key not found: $SSH_PUBLIC_KEY"
    exit 1
fi

# ==========================================
# Validation
# ==========================================

if qm status "$VM_ID" &>/dev/null; then
    echo "VM ID $VM_ID already exists"
    exit 1
fi

if [[ ! "$VM_ID" =~ ^[0-9]+$ ]] ||
   [[ ! "$VM_CORES" =~ ^[0-9]+$ ]] ||
   [[ ! "$VM_MEMORY" =~ ^[0-9]+$ ]]; then
    echo "Invalid numeric configuration"
    exit 1
fi

if ! pvesm status | awk -v s="$VM_STORAGE" '$1 == s && $3 == "active" {found=1} END {exit !found}'; then
    echo "Storage is not active: $VM_STORAGE"
    exit 1
fi

# ==========================================
# Install dependencies
# ==========================================

install_package libguestfs-tools
install_package curl
install_package wget

mkdir -p "$ISO_PATH" "$SCRIPT_TMP_PATH"

# ==========================================
# Download Ubuntu Cloud Image
# ==========================================

IMAGE_NAME="ubuntu-${UBUNTU_VER}-server-cloudimg-amd64.img"

IMAGE_URL="https://cloud-images.ubuntu.com/releases/${UBUNTU_VER}/release/${IMAGE_NAME}"

IMAGE_DIR="https://cloud-images.ubuntu.com/releases/${UBUNTU_VER}/release"

IMAGE_PATH="${SCRIPT_TMP_PATH}/${IMAGE_NAME}"

echo "Downloading Ubuntu ${UBUNTU_VER}..."

wget -q "$IMAGE_URL" -O "$IMAGE_PATH"

echo "Verifying SHA256..."

EXPECTED_SHA256=$(
    curl -fsSL "${IMAGE_DIR}/SHA256SUMS" |
    awk -v f="$IMAGE_NAME" '$2 == f || $2 == "*" f {print $1}'
)

if [[ -z "$EXPECTED_SHA256" ]]; then
    echo "Error: SHA256 checksum not found"
    exit 1
fi

echo "${EXPECTED_SHA256}  ${IMAGE_PATH}" | sha256sum -c -

# ==========================================
# Customize Ubuntu image
# ==========================================

echo "Enabling CPU hotplug..."

virt-customize -a "$IMAGE_PATH" \
    --run-command \
    'echo '\''SUBSYSTEM=="cpu", ACTION=="add", TEST=="online", ATTR{online}=="0", ATTR{online}="1"'\'' > /lib/udev/rules.d/80-hotplug-cpu.rules'

echo "Installing QEMU Guest Agent..."

virt-customize -a "$IMAGE_PATH" \
    --run-command \
    'apt-get update && apt-get install -y qemu-guest-agent && systemctl enable qemu-guest-agent'

echo "Resetting machine ID..."

virt-customize -a "$IMAGE_PATH" \
    --run-command 'truncate -s 0 /etc/machine-id'

# ==========================================
# Create VM
# ==========================================

echo "Creating VM ${VM_ID}..."

qm create "$VM_ID" \
    --name "$VM_NAME" \
    --memory "$VM_MEMORY" \
    --cores "$VM_CORES" \
    --cpu host \
    --net0 "virtio,bridge=${VM_BRIDGE}" \
    --ostype l26 \
    --onboot 1

# ==========================================
# Import Ubuntu disk
# ==========================================

echo "Importing Ubuntu disk..."

qm set "$VM_ID" \
    --scsihw virtio-scsi-single \
    --virtio0 "${VM_STORAGE}:0,import-from=${IMAGE_PATH}"

# ==========================================
# Configure VM
# ==========================================

echo "Configuring VM..."

qm set "$VM_ID" \
    --boot order=virtio0 \
    --ide2 "${VM_STORAGE}:cloudinit" \
    --serial0 socket \
    --vga serial0 \
    --agent enabled=1,fstrim_cloned_disks=1 \
    --ciuser "$VM_USERNAME" \
    --sshkeys "$SSH_PUBLIC_KEY" \
    --ipconfig0 ip=dhcp

# ==========================================
# Resize disk
# ==========================================

echo "Resizing disk to ${VM_DISK_SIZE}..."

qm resize "$VM_ID" virtio0 "$VM_DISK_SIZE"

# ==========================================
# Start VM
# ==========================================

echo "Starting VM..."

qm start "$VM_ID"

echo ""
echo "=========================================="
echo "Ubuntu VM created successfully!"
echo "=========================================="
echo "VM ID:      $VM_ID"
echo "VM Name:    $VM_NAME"
echo "Ubuntu:     $UBUNTU_VER"
echo "CPU:        $VM_CORES cores"
echo "Memory:     $VM_MEMORY MB"
echo "Disk:       $VM_DISK_SIZE"
echo "Storage:    $VM_STORAGE"
echo "Bridge:     $VM_BRIDGE"
echo "Username:   $VM_USERNAME"
echo "=========================================="

echo "Cloud-init status:"
qm cloudinit status "$VM_ID" || true

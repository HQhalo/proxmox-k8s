#!/usr/bin/env bash

set -Eeuo pipefail

SCHEMATIC_ID="ef1a21c68884e01c5ae1efdda4ebeb75389656d6131207e2412212c8c8ca2a1c"

TALOS_VERSION="1.15.0"

function download_talos_image() {
  local workdir="tmp/talos"
  rm -rf "$workdir"
  mkdir -p "$workdir"

  echo "Downloading Talos image version ${TALOS_VERSION}..."
  echo "https://factory.talos.dev/image/${SCHEMATIC_ID}/v${TALOS_VERSION}/nocloud-amd64.raw.xz"
  curl -fL \
    "https://factory.talos.dev/image/${SCHEMATIC_ID}/v${TALOS_VERSION}/nocloud-amd64.raw.xz" \
    -o "$workdir/nocloud-amd64.raw.xz"

  echo "Extracting Talos image..."
  unxz -f "$workdir/nocloud-amd64.raw.xz"

  echo "Converting Talos image to qcow2 format..."
  qemu-img convert \
    -O qcow2 \
    "$workdir/nocloud-amd64.raw" \
    "$workdir/talos-${TALOS_VERSION}.qcow2"

  rm -f "$workdir/nocloud-amd64.raw"
  rm -f "$workdir/nocloud-amd64.raw.xz"
  echo "Talos image downloaded and converted successfully."
}

download_talos_image

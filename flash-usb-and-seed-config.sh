#!/usr/bin/env bash
#
# Flash the Homebridge Raspbian image to a USB/SD device and seed it with
# your own config.json (automations) plus optional WiFi credentials and SSH
# access, so the Pi comes up fully configured on first boot.
#
# Usage:
#   sudo ./flash-usb-and-seed-config.sh --image <path-to.img[.xz]> --device </dev/sdX> \
#       [--config <path-to-config.json>] [--ssh] \
#       [--wifi-ssid <ssid>] [--wifi-password <password>] [--wifi-country <CC>]
#
# WARNING: --device is wiped entirely. Double-check it with `lsblk` first.

set -euo pipefail

IMAGE=""
DEVICE=""
CONFIG=""
ENABLE_SSH=0
WIFI_SSID=""
WIFI_PASSWORD=""
WIFI_COUNTRY="US"

usage() {
  grep '^#' "$0" | sed 's/^#//' | sed '1d'
  exit 1
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --image) IMAGE="$2"; shift 2 ;;
    --device) DEVICE="$2"; shift 2 ;;
    --config) CONFIG="$2"; shift 2 ;;
    --ssh) ENABLE_SSH=1; shift ;;
    --wifi-ssid) WIFI_SSID="$2"; shift 2 ;;
    --wifi-password) WIFI_PASSWORD="$2"; shift 2 ;;
    --wifi-country) WIFI_COUNTRY="$2"; shift 2 ;;
    -h|--help) usage ;;
    *) echo "Unknown argument: $1" >&2; usage ;;
  esac
done

[[ -z "$IMAGE" || -z "$DEVICE" ]] && { echo "Error: --image and --device are required." >&2; usage; }
[[ "$(id -u)" -eq 0 ]] || { echo "Error: run this script with sudo." >&2; exit 1; }
[[ -f "$IMAGE" ]] || { echo "Error: image not found at $IMAGE" >&2; exit 1; }
[[ -b "$DEVICE" ]] || { echo "Error: $DEVICE is not a block device." >&2; exit 1; }
[[ -n "$CONFIG" && ! -f "$CONFIG" ]] && { echo "Error: config not found at $CONFIG" >&2; exit 1; }

echo "About to ERASE and flash $IMAGE onto $DEVICE."
read -rp "Type the device name again to confirm (${DEVICE}): " CONFIRM
[[ "$CONFIRM" == "$DEVICE" ]] || { echo "Confirmation did not match. Aborting."; exit 1; }

echo "Unmounting any mounted partitions on $DEVICE ..."
for part in "${DEVICE}"*?; do
  mountpoint -q "$part" 2>/dev/null && umount "$part" || true
done

echo "Writing image to $DEVICE (this can take several minutes) ..."
if [[ "$IMAGE" == *.xz ]]; then
  xzcat "$IMAGE" | dd of="$DEVICE" bs=4M conv=fsync status=progress
else
  dd if="$IMAGE" of="$DEVICE" bs=4M conv=fsync status=progress
fi
sync
partprobe "$DEVICE" 2>/dev/null || true
sleep 2

BOOT_PART="${DEVICE}1"
ROOT_PART="${DEVICE}2"
BOOT_MNT="$(mktemp -d)"
ROOT_MNT="$(mktemp -d)"
cleanup() { umount "$BOOT_MNT" 2>/dev/null || true; umount "$ROOT_MNT" 2>/dev/null || true; rmdir "$BOOT_MNT" "$ROOT_MNT" 2>/dev/null || true; }
trap cleanup EXIT

mount "$BOOT_PART" "$BOOT_MNT"

if [[ "$ENABLE_SSH" -eq 1 ]]; then
  echo "Enabling SSH on first boot ..."
  touch "$BOOT_MNT/ssh"
fi

if [[ -n "$WIFI_SSID" ]]; then
  echo "Writing WiFi credentials ..."
  cat > "$BOOT_MNT/wpa_supplicant.conf" <<EOF
country=${WIFI_COUNTRY}
ctrl_interface=DIR=/var/run/wpa_supplicant GROUP=netdev
update_config=1

network={
    ssid="${WIFI_SSID}"
    psk="${WIFI_PASSWORD}"
}
EOF
fi

if [[ -n "$CONFIG" ]]; then
  echo "Seeding Homebridge config (automations) onto the root filesystem ..."
  mount "$ROOT_PART" "$ROOT_MNT"
  mkdir -p "$ROOT_MNT/var/lib/homebridge"
  cp "$CONFIG" "$ROOT_MNT/var/lib/homebridge/config.json"
  chown 1000:1000 "$ROOT_MNT/var/lib/homebridge/config.json" 2>/dev/null || true
fi

echo "Done. Safely eject $DEVICE, plug it into the Pi, and power it on."

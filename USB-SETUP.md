# USB / SD Flashing + Automation Seeding

This guide covers preparing a USB drive (or SD card) as a bootable "home
base" for the Pi: flash the Homebridge image onto it, drop in your own
`config.json` automations, and boot the Pi straight into a ready-to-run
Homebridge instance.

## 1. Get the image

Download the latest release for your Pi model from the
[releases page](https://github.com/homebridge/homebridge-raspbian-image/releases/latest)
(32-bit or 64-bit `.img.xz`).

## 2. Prepare your `config.json`

Export or write the Homebridge `config.json` containing the accessories,
platforms, and automations you want this Pi to run. Keep it on your computer,
e.g. `~/homebridge-config.json`.

## 3. Flash the USB drive and seed the config

Find your USB device with `lsblk` (look for the right size/label — **do not
guess**, picking the wrong device will erase it). Then run:

```sh
sudo ./flash-usb-and-seed-config.sh \
  --image ~/Downloads/homebridge-arm64-lite.img.xz \
  --device /dev/sdX \
  --config ~/homebridge-config.json \
  --ssh \
  --wifi-ssid "YourNetwork" --wifi-password "YourPassword"
```

- `--config` copies your file to `/var/lib/homebridge/config.json` on the
  image's root filesystem, so Homebridge loads your automations on first
  boot.
- `--ssh` enables SSH access (skip if you only need the WiFi/Ethernet +
  Config UI flow).
- `--wifi-ssid`/`--wifi-password` are optional if you're using Ethernet
  instead.

The script will ask you to re-type the device path as a confirmation before
it wipes anything.

## 4. Boot the Pi

1. Eject the USB drive/SD card safely.
2. Plug it into the Raspberry Pi.
3. Power on the Pi and wait 1-2 minutes for first boot.
4. Find the Pi on your network (`http://homebridge.local` or check your
   router's DHCP client list) and open the Homebridge Config UI to confirm
   your automations loaded.

See the main [README](README.md) for more on network setup and managing
Homebridge once it's running.

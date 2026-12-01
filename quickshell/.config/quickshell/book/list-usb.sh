#!/bin/sh

usb_devices=/sys/bus/usb/devices
[ -d "$usb_devices" ] && [ -r "$usb_devices" ] || exit 1

# Numbered paths identify attached devices. Root hubs use usbN paths.
for device in "$usb_devices"/[0-9]*; do
    [ -r "$device/idVendor" ] && [ -r "$device/idProduct" ] || continue
    { IFS= read -r vendor < "$device/idVendor"; } 2>/dev/null || continue
    { IFS= read -r product_id < "$device/idProduct"; } 2>/dev/null || continue

    manufacturer=
    product=
    { IFS= read -r manufacturer < "$device/manufacturer"; } 2>/dev/null || :
    { IFS= read -r product < "$device/product"; } 2>/dev/null || :
    name=${manufacturer:+$manufacturer }${product}
    printf '%s\t%s:%s\t%s\n' "${device##*/}" "$vendor" "$product_id" "${name:-USB デバイス}"
done

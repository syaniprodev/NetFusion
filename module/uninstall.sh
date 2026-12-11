#!/system/bin/sh
pm uninstall com.netfusion.app > /dev/null 2>&1
MODDIR="${0%/*}"
[ -f "$MODDIR/pimp/pimp.sh" ] && sh "$MODDIR/pimp/pimp.sh" reset
rm -rf /data/adb/NetFusion
settings delete global network_avoid_bad_wifi
settings delete global ble_scan_always_enabled
settings delete global mobile_data_always_on
settings delete global wifi_scan_throttle_enabled

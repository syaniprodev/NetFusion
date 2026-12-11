#!/system/bin/sh
TargetDevice="fog"

Die() {
    command -v abort > /dev/null 2>&1 && abort "$1"
    echo "$1" >&2
    exit 1
}

[ -n "$MODPATH" ] || Die "MODPATH is Not Set"

Print() { ui_print "- $*"; }

ReportDevice() {
    Print "Checking Device Compatibility..."
    Print "Brand: $(resetprop ro.product.brand)"
    Print "Model: $(resetprop ro.product.model)"
    Print "Android: $(resetprop ro.build.version.release)"
    Print "Kernel: $(uname -r)"
    Print "Architecture: $(resetprop ro.product.cpu.abi)"
}

ConfigureVendor() {
    Device=$(resetprop ro.product.device 2> /dev/null)
    [ -n "$Device" ] || Die "Unable to read device codename"
    if [ "$Device" = "$TargetDevice" ]; then
        Config="$MODPATH/system/vendor/etc/wifi/WCNSS_qcom_cfg.ini"
        [ -f "$Config" ] && [ -s "$Config" ] || Die "Vendor Wi-Fi configuration is missing or empty"
        Print "Device is $TargetDevice"
    else
        Print "Device isn't $TargetDevice"
        Print "Delete Vendor Configuration"
        rm -rf "$MODPATH/system" || Die "Unable to delete vendor configuration"
        Print "Skip System Mount"
        touch "$MODPATH/skip_mount" || Die "Unable to set skip mount flag"
    fi
}

ReportDevice
ConfigureVendor
set_perm "$MODPATH/bin/pingtweak" 0 0 0755
"$MODPATH/bin/pingtweak" selftest > /dev/null 2>&1 && Print "Rust engine: OK" || Print "Rust engine: not runnable, using shell scripts"
Print "Configuring Network..."
for Old in VinNet; do
    [ -d "/data/adb/modules/$Old" ] && Print "WARNING: $Old is installed too. Both tune the same kernel values, disable $Old after this install."
done
Print "Installing NetFusion (VinNet + PingPimp)..."

# companion app (replaces the WebUI)
cp "$MODPATH/NetFusion.apk" /data/local/tmp/NetFusion.apk
if pm install -r /data/local/tmp/NetFusion.apk > /dev/null 2>&1 || { pm uninstall com.netfusion.app > /dev/null 2>&1; pm install /data/local/tmp/NetFusion.apk > /dev/null 2>&1; }; then
    ui_print "- App NetFusion terpasang. Beri izin root di root manager."
else
    ui_print "! App gagal dipasang. Ekstrak NetFusion.apk dari zip modul lalu pasang manual."
fi
rm -f /data/local/tmp/NetFusion.apk

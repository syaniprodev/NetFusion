#!/system/bin/sh
# usage: installapp.sh <moddir>  (prints pm output; marker .install_app = retry at next boot)
M="$1"; T=/data/local/tmp/NetFusion.apk
T="${NF_TMP:-$T}"
cp "$M/NetFusion.apk" "$T" || exit 1
Out=$(pm install -r "$T" 2>&1); Rc=$?
# uninstall only for a signature mismatch, never for other failures
case "$Out" in
    *INSTALL_FAILED_UPDATE_INCOMPATIBLE*) pm uninstall com.netfusion.app > /dev/null 2>&1; Out=$(pm install "$T" 2>&1); Rc=$? ;;
esac
rm -f "$T"
echo "$Out"
exit $Rc

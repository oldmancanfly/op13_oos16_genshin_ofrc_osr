#!/system/bin/sh
# Reset COSA feature cache on uninstall so otsr_enable returns cleanly to stock state
SP="/data/data/com.oplus.cosa/shared_prefs/prop_and_oplus_feature_sp.xml"
if [ -f "$SP" ]; then
    am force-stop com.oplus.cosa >/dev/null 2>&1
    rm -f "$SP"
fi

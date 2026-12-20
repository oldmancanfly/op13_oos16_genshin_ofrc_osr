#!/system/bin/sh
# Wait until boot completes AND credential-encrypted (CE) storage is unlocked (FBE-safe)
while [ "$(getprop sys.boot_completed)" != "1" ] || [ ! -d "/sdcard/Android" ]; do
    sleep 3
done
sleep 5

# One-shot refresh for COSA stale feature cache (otsr_enable cached as 0)
SP="/data/data/com.oplus.cosa/shared_prefs/prop_and_oplus_feature_sp.xml"
if [ -f "$SP" ] && grep -q 'oplus.software.display.game.otsr_enable" value="0"' "$SP"; then
    am force-stop com.oplus.cosa >/dev/null 2>&1
    rm -f "$SP"
fi

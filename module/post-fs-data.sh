#!/system/bin/sh
MODDIR=${0%/*}

bind_file() {
    SRC="$MODDIR/files$1"
    TGT="$1"
    if [ -f "$SRC" ] && [ -s "$SRC" ] && [ -f "$TGT" ]; then
        chmod 0644 "$SRC"
        chown 0:0 "$SRC"
        chcon --reference="$TGT" "$SRC" 2>/dev/null || chcon u:object_r:system_file:s0 "$SRC" 2>/dev/null
        if ! grep -Fq " $TGT " /proc/1/mountinfo 2>/dev/null; then
            mount --bind "$SRC" "$TGT"
        fi
    fi
}

bind_file "/my_product/etc/extension/sys_graphic_enhancement_config.json"
bind_file "/my_product/etc/extension/sys_game_manager_config.json"
bind_file "/my_product/etc/permissions/oplus.product.features_gameeco_unique.xml"

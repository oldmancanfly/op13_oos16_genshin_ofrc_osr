#!/system/bin/sh
SKIPMOUNT=true
PROPFILE=false
POSTFSDATA=true
LATESTARTSERVICE=true

ui_print "================================================"
ui_print " 一加 13 国际版原神 120 帧插帧与 3D 超分恢复"
ui_print " 作者: Gemini, null"
ui_print "================================================"

# Locate POSIX awk (prefer BusyBox awk in KSU/APatch/Magisk, fallback to /system/bin/awk)
AWK_MODE=""
AWK_PATH=""
for cand in /data/adb/ksu/bin/busybox /data/adb/ap/bin/busybox /data/adb/magisk/busybox; do
    if [ -x "$cand" ] && "$cand" awk 'BEGIN{exit 0}' 2>/dev/null; then
        AWK_MODE="busybox"
        AWK_PATH="$cand"
        break
    fi
done
if [ -z "$AWK_MODE" ] && command -v awk >/dev/null 2>&1; then
    AWK_MODE="awk"
    AWK_PATH="$(command -v awk)"
fi
if [ -z "$AWK_MODE" ]; then
    abort "[错误] 未找到 awk，无法动态修补系统配置。"
fi

run_awk() {
    if [ "$AWK_MODE" = "busybox" ]; then
        "$AWK_PATH" awk "$@"
    else
        "$AWK_PATH" "$@"
    fi
}

# Device & environment info
BRAND=$(getprop ro.product.brand)
MODEL=$(getprop ro.product.model)
DISPLAY_ID=$(getprop ro.build.display.id)
SOC=$(getprop ro.soc.model)
ui_print "- 机型: $BRAND $MODEL ($SOC)"
ui_print "- 系统: $DISPLAY_ID"

if [ ! -e "/dev/oplus_sync" ]; then
    ui_print "! [提示] 未检测到 /dev/oplus_sync，内核可能不支持 OFRC 2.0 硬件同步。"
fi

# Target files to dynamically patch from current ROM
F_GRAPHIC="/my_product/etc/extension/sys_graphic_enhancement_config.json"
F_GMAN="/my_product/etc/extension/sys_game_manager_config.json"
F_FEAT="/my_product/etc/permissions/oplus.product.features_gameeco_unique.xml"

for f in "$F_GRAPHIC" "$F_GMAN" "$F_FEAT"; do
    if [ ! -f "$f" ]; then
        abort "[错误] 缺少目标文件: $f (请确认机型为一加 13 / OxygenOS 16)"
    fi
done

mkdir -p "$MODPATH/files/my_product/etc/extension"
mkdir -p "$MODPATH/files/my_product/etc/permissions"

# Helper: quick structural JSON balance check (braces & brackets)
check_json_balance() {
    run_awk '
    BEGIN { b=0; s=0; in_str=0; esc=0; lines=0 }
    {
        lines++
        for (i=1; i<=length($0); i++) {
            c = substr($0, i, 1)
            if (in_str) {
                if (esc) esc=0
                else if (c=="\\") esc=1
                else if (c=="\"") in_str=0
            } else {
                if (c=="\"") in_str=1
                else if (c=="{") b++
                else if (c=="}") b--
                else if (c=="[") s++
                else if (c=="]") s--
            }
        }
    }
    END { if (lines < 5 || in_str || b != 0 || s != 0) exit 1 }
    ' "$1"
}

ui_print "- [1/3] 动态修补 sys_graphic_enhancement_config.json ..."
run_awk -f "$MODPATH/common/patch_graphic_enhancement.awk" "$F_GRAPHIC" > "$MODPATH/files$F_GRAPHIC"
RC=$?
if [ "$RC" -ne 0 ] || ! check_json_balance "$MODPATH/files$F_GRAPHIC"; then
    abort "[错误] 修补 sys_graphic_enhancement_config.json 失败 (rc=$RC)。"
fi

ui_print "- [2/3] 动态修补 sys_game_manager_config.json ..."
run_awk -f "$MODPATH/common/patch_game_manager.awk" "$F_GMAN" > "$MODPATH/files$F_GMAN"
RC=$?
if [ "$RC" -eq 2 ]; then
    ui_print "! [警告] 当前系统 sys_game_manager_config.json 缺少 com.miHoYo.Yuanshen 策略表，插帧可能无法生效。"
elif [ "$RC" -ne 0 ]; then
    abort "[错误] 修补 sys_game_manager_config.json 失败 (rc=$RC)。"
fi
if ! check_json_balance "$MODPATH/files$F_GMAN"; then
    abort "[错误] sys_game_manager_config.json 校验失败。"
fi

ui_print "- [3/3] 动态修补 oplus.product.features_gameeco_unique.xml ..."
run_awk -f "$MODPATH/common/patch_gameeco_features.awk" "$F_FEAT" > "$MODPATH/files$F_FEAT"
RC=$?
if [ "$RC" -ne 0 ] || ! grep -q "oplus.software.display.game.otsr_enable" "$MODPATH/files$F_FEAT"; then
    abort "[错误] 修补 oplus.product.features_gameeco_unique.xml 失败 (rc=$RC)。"
fi

# Set permissions
chmod 0644 "$MODPATH/files$F_GRAPHIC" "$MODPATH/files$F_GMAN" "$MODPATH/files$F_FEAT"
chmod 0755 "$MODPATH/post-fs-data.sh" "$MODPATH/service.sh" "$MODPATH/action.sh" "$MODPATH/uninstall.sh"

ui_print ""
ui_print "✓ 全部 3 个配置已基于你的当前系统版本动态生成！"
ui_print ""
ui_print "================================================"
ui_print " [重要] KernelSU / KernelSU Next 用户必做一步："
ui_print " 1. 打开 KernelSU 管理器 -> 超级用户"
ui_print " 2. 右上角菜单 -> 勾选「显示系统应用」"
ui_print " 3. 搜索 com.oplus.cosa (应用增强服务)"
ui_print " 4. 切换为自定义配置，不要开 Root 权限，"
ui_print "    只把「卸载模块」开关关闭。"
ui_print " 5. 重启手机生效。重启后点击本模块「操作」按钮"
ui_print "    可一键自检插帧与超分是否全部就绪。"
ui_print "================================================"

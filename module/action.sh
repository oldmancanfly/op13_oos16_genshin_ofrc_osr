#!/system/bin/sh
MODDIR=${0%/*}

echo "================================================"
echo " 一加 13 国际版原神插帧与超分 一键自检"
echo "================================================"

# 1. Hardware sync node
if [ -e "/dev/oplus_sync" ]; then
    echo "[正常] /dev/oplus_sync 节点存在"
else
    echo "[失败] 缺少 /dev/oplus_sync，当前内核不支持 OFRC 2.0"
fi

# 2. Check global bind mounts
for tgt in \
    "/my_product/etc/extension/sys_graphic_enhancement_config.json" \
    "/my_product/etc/extension/sys_game_manager_config.json" \
    "/my_product/etc/permissions/oplus.product.features_gameeco_unique.xml"; do
    if grep -Fq " $tgt " /proc/1/mountinfo 2>/dev/null; then
        echo "[正常] 已挂载: $tgt"
    else
        echo "[失败] 未挂载: $tgt (请检查模块是否启用并重启)"
    fi
done

# 3. Check COSA feature cache
SP="/data/data/com.oplus.cosa/shared_prefs/prop_and_oplus_feature_sp.xml"
if [ -f "$SP" ]; then
    if grep -q 'oplus.software.display.game.otsr_enable" value="1"' "$SP"; then
        echo "[正常] COSA 超分 2.0 缓存已激活 (otsr_enable=1)"
    elif grep -q 'oplus.software.display.game.otsr_enable" value="0"' "$SP"; then
        echo "[修复] 检测到旧缓存 otsr_enable=0，正在刷新 COSA 缓存..."
        am force-stop com.oplus.cosa >/dev/null 2>&1
        rm -f "$SP"
        echo "[正常] 旧缓存已清除，下次进游戏自动生效"
    else
        echo "[提示] 缓存尚未写入 otsr_enable，进入一次游戏后会自动生成"
    fi
else
    echo "[提示] COSA 特性缓存尚未生成，进入一次游戏后会自动写入"
fi

# 4. Check whether COSA process can see sys_game_manager_config.json (KernelSU umount check)
check_cosa_mount() {
    CPID=$(pidof com.oplus.cosa 2>/dev/null)
    if [ -z "$CPID" ]; then
        am startservice -n com.oplus.cosa/.service.COSAService >/dev/null 2>&1
        sleep 2
        CPID=$(pidof com.oplus.cosa 2>/dev/null)
    fi
    if [ -n "$CPID" ] && grep -Fq "sys_game_manager_config.json" "/proc/$CPID/mountinfo" 2>/dev/null; then
        return 0
    fi
    return 1
}

if check_cosa_mount; then
    echo "[正常] 应用增强服务 (PID=$CPID) 已正确读取新版插帧策略表"
else
    # Restart COSA once in case user just turned off Unmount modules in KernelSU Manager
    am force-stop com.oplus.cosa >/dev/null 2>&1
    sleep 1
    am startservice -n com.oplus.cosa/.service.COSAService >/dev/null 2>&1
    sleep 2
    if check_cosa_mount; then
        echo "[正常] 已自动重启应用增强服务 (PID=$CPID)，新版插帧策略表已生效"
    elif [ -n "$CPID" ]; then
        echo ""
        echo "[警告] 应用增强服务 (com.oplus.cosa) 被卸载了模块！"
        echo "       这会导致插帧有开关但完全无效果。"
        echo "       解决方法 (KernelSU / KernelSU Next)："
        echo "       打开管理器 -> 超级用户 -> 右上角显示系统应用 ->"
        echo "       搜索 com.oplus.cosa -> 自定义配置 -> 关闭「卸载模块」"
        echo "       (切勿开启 Root 权限)，改完后再次点击本操作按钮即可生效。"
        echo ""
    else
        echo "[提示] 应用增强服务暂未运行，打开一次原神后再点自检可复核"
    fi
fi

# 5. Live framequality check if game is running
FQ=$(dumpsys activity service com.oplus.cosa/.service.GameEventService framequality 2>/dev/null | grep -m 1 "framequality version")
if [ -n "$FQ" ]; then
    echo "[信息] 实时策略表: $FQ"
fi

echo "================================================"
echo "自检完成"

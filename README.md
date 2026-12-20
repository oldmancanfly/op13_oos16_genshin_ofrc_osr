# 一加 13 国际版原神 120 帧插帧与 3D 超分恢复模块

作者：Gemini, null

适用于刷入国际版 OxygenOS 16 的一加 13，恢复在国际版中被隐藏或屏蔽的《原神》120 帧插帧（OFRC 2.0）与 3D 超级分辨率（OSR 2.0）功能，支持国服与国际服等多个渠道包名。

## 适用范围与实测环境

- 实测机型与系统：OnePlus 13 (`CPH2653` / 硬件代号 `23821` / `SM8750`)，OxygenOS 16 `CPH2653_16.0.0.210(EX01)`
- 兼容范围：原则上兼容同机型其他区域（EU / GLO / IN / NA）或小版本的 OxygenOS 16，安装脚本会自动基于你当前 ROM 的原始文件动态修补
- 支持的 Root 框架：KernelSU / KernelSU Next / APatch / Magisk
- 支持的原神包名：
  - `com.miHoYo.Yuanshen`（国服官服）
  - `com.miHoYo.GenshinImpact`（国际服）
  - `com.miHoYo.ys.bilibili`（B 站服）
  - `com.miHoYo.ys.mi`（小米渠道服）

## 模块特点

1. **安装时动态修补，不夹带原厂专有配置**：刷入时通过纯 POSIX `awk` 读取并修补你手机当前的 `/my_product` 配置文件，保留你当前系统版本的新增游戏条目与设备参数，体积不足 10KB。
2. **安全单文件挂载**：在 `post-fs-data.sh` 中仅对 3 个目标文件执行单文件 `mount --bind`，不会覆盖整个 `/my_product` 目录，也不会与其他温控、高刷模块冲突。
3. **自动修复超分 2.0 旧缓存**：`service.sh` 会在重启完成并解锁后一次性检测 COSA 的旧缓存文件，如果 `otsr_enable` 仍被缓存为 `0`，自动清理使其重建为 `1`。
4. **内置一键自检与修复按钮**：在 KernelSU / APatch / Magisk 管理器中点击模块的「操作 / Action」按钮，即可实时检查 `/dev/oplus_sync`、挂载状态、COSA 是否被卸载模块、以及超分缓存是否激活。

## 前置要求

- 手机已获取 Root 权限（KernelSU / KernelSU Next / APatch / Magisk）。
- 已屏蔽或隐藏系统组件对 Root 环境的检测（系统侧 `GameColorx` 在检测到 Root 时会触发安全拦截，导致游戏助手开关灰显或无法下发）。

## 安装与使用步骤

1. 在管理器中刷入发布包 `dist/op13_oos16_genshin_ofrc_osr_v2.0.zip`。
2. **KernelSU / KernelSU Next 用户必做一步（极关键，否则插帧有开关无效果）**：
   - 打开 KernelSU 管理器 -> 进入底部「超级用户」页
   - 点击右上角菜单 -> 勾选「显示系统应用」
   - 搜索 `com.oplus.cosa`（应用增强服务）并点进去
   - 切换为「自定义配置」，**不要开启超级用户权限**，只需要把下方的「卸载模块」开关**关闭**
   - 说明：应用增强服务自身不包含 Root 检测（环境检测位于 `system_server`），仅对其关闭「卸载模块」不会影响原神或金融类应用的 Root 隐藏。
3. 重启手机。
4. 重启完成后，在管理器中点击本模块的「操作 / Action」按钮运行一键自检，确认所有检查项均为 `[正常]`。
5. 进入《原神》，将游戏助手性能模式切至**电竞模式**（49°C 以下为 60 插 120 帧；均衡模式下为 45 插 90 帧），在游戏内将帧率设为 60，随后在侧边栏开启**游戏插帧**和/或**超级分辨率**即可体验。

## 为什么国际版 OxygenOS 16 原神插帧和超分 2.0 会失效（技术原理）

通过对 OxygenOS 16 `oplus-services.jar`、`COSA.apk`（应用增强服务）及 `Colorx.apk`（`libcolorx.so`）的完整逆向分析，确认一加 13 国际版底层 `libcolorx.so` 没有任何海外区域拦截，失效完全由上层 3 处配置与缓存导致：

1. **`/my_product/etc/extension/sys_graphic_enhancement_config.json` 缺少白名单**
   - 国际版删掉了 `ofrc_2_0_white_list` 与 `osr_2_0_white_list`，且 `default_vulkan_list`、`edr3_white_list` 等列表缺少国服/渠道服原神包名。
   - 结果：`system_server` 中的 `GameColorx.getGamingFunctionCapability()` 无法返回 `OFRC 2.0 (32)` 和 `OSR 2.0 (256)` 能力位，游戏助手侧边栏不显示开关。
2. **`/my_product/etc/extension/sys_game_manager_config.json` 的 `resv1` 留空**
   - 国际版文件内其实已内置完整的 `com.miHoYo.Yuanshen` 120 帧策略表（电竞模式 49°C 以下 `frameInsert: 9` 即 60→120 帧），但把同文件 `feature.frameQuality.resv1` 留空。
   - 结果：COSA 判定该游戏不加载策略表，策略值落空为 `0`，计算目标插帧帧率为 `0` 后直接返回错误码 `-1000` 中止，导致界面有开关但从未向 ColorX 下发 `setGamingOfrcState(1, 60, 120)`。
   - 同时由于该文件由 `com.oplus.cosa`（普通应用 UID）直接读取，在 KernelSU 默认开启「卸载模块」时，必须仅对 `com.oplus.cosa` 关闭「卸载模块」，COSA 才能读到挂载后的新版配置。
3. **`/my_product/etc/permissions/oplus.product.features_gameeco_unique.xml` 缺少 `otsr_enable` 且被 COSA 永久缓存**
   - 国际版缺少 `oplus.software.display.game.otsr_enable` 特性声明，导致 COSA 跳过 OSR 2.0 下发分支。
   - 即便补上特性声明，COSA 会把历史查询结果永久缓存在 `/data/data/com.oplus.cosa/shared_prefs/prop_and_oplus_feature_sp.xml` 且不再重新查询，因此必须清理一次旧缓存使其重建为 `1`。

## 常见问题

- **插帧开关已打开但帧率还是 60？**
  - 先点击模块「操作 / Action」按钮自检，99% 的情况是 KernelSU 没对 `com.oplus.cosa` 关闭「卸载模块」。
  - 确认游戏内帧率已设为 60，且游戏助手性能模式为「电竞模式」，机身温度未超过 49°C 降档阈值。
  - 在登录界面或静态 UI 画面下，ColorX 会自动暂停插帧，进入 3D 大世界移动视角后才会触发 120 帧插帧。
- **系统 OTA 更新后怎么处理？**
  - 建议在系统 OTA 重启后，先在管理器中禁用本模块重启一次（或直接卸载重刷），再重新刷入本模块压缩包，让安装脚本基于新版本系统的 `/my_product` 文件重新生成补丁。
- **如何彻底卸载还原？**
  - 在管理器中卸载本模块并重启手机即可。`uninstall.sh` 会同步清理 COSA 特性缓存，系统分区全程未被修改。

## 自行打包与测试（开发者）

- 运行自动化测试套件（使用 `sh -n`、`mawk`、`gawk --posix` 与 Python JSON/XML 校验幂等性与边界情况）：
  ```bash
  python scripts/test_patchers.py
  ```
- 重新打包可刷入 Zip：
  ```bash
  python scripts/build_zip.py
  ```

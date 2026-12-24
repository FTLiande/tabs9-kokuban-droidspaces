# Galaxy Tab S9 (SM8550) Kokuban BakaSU + Droidspaces 自动构建仓库

本仓库自动跟踪上游 [`YuzakiKokuban/android_kernel_samsung_sm8550_TabS9`](https://github.com/YuzakiKokuban/android_kernel_samsung_sm8550_TabS9)（默认 `bakasu` 分支，亦可手动选择 `main` / LKM 分支），复用 [`Kokuban_Kernel_CI_Center`](https://github.com/YuzakiKokuban/Kokuban_Kernel_CI_Center) 的官方工具链与构建流程，并自动合入 [`Droidspaces-OSS`](https://github.com/ravindu644/Droidspaces-OSS/blob/main/Documentation/zh-CN/Kernel-Configuration.md) 所需的 **GKI 5.15 kABI 补丁与内核配置**，编译产出可刷入的 AnyKernel3 `.zip` 与原始 `Image` 并自动发布到 **Releases**。

## 自动化机制

- **每日自动巡检**：工作流每天定时（UTC 03:00 / 北京时间 11:00）检查上游 `bakasu` 分支最新 commit SHA，并与 `upstream_state.json` 对比；仅当上游有新提交时自动拉取编译、发布新 Release 并回写状态。
- **随时手动触发**：在 **Actions → Build Tab S9 Kokuban Droidspaces Kernel → Run workflow** 中可随时手动构建（支持选择 `bakasu` 或 `main` 分支，以及强制重编）。

## 合入的 Droidspaces GKI 5.15 改动

1. **SYSVIPC kABI 填充补丁**：[`patches/001.GKI-below-6.12-fix_sysvipc_kabi_6_7_8.patch`](patches/001.GKI-below-6.12-fix_sysvipc_kabi_6_7_8.patch)
   - 将 `task_struct` 中的 `sysvsem` / `sysvshm` 移入预留的 `ANDROID_KABI_RESERVE(6/7/8)` 槽位，避免开启 `CONFIG_SYSVIPC` 破坏三星原厂厂商模块 kABI。
2. **GKI 安全配置片段**：[`configs/droidspaces-gki.fragment`](configs/droidspaces-gki.fragment)
   - 启用 `CONFIG_SYSVIPC`、`CONFIG_POSIX_MQUEUE`、`CONFIG_IPC_NS`、`CONFIG_PID_NS`、`CONFIG_USER_NS`、`CONFIG_DEVTMPFS`、`CONFIG_NETFILTER_XT_MATCH_ADDRTYPE`、`CONFIG_IP6_NF_NAT`、`CONFIG_IP6_NF_TARGET_MASQUERADE`、`CONFIG_MACVLAN`、`CONFIG_TMPFS_POSIX_ACL`、`CONFIG_TMPFS_XATTR` 以及 UFW / Fail2ban 所需 netfilter 选项。
   - 按官方 GKI 规范**刻意保持 `CONFIG_CFS_BANDWIDTH` 与 `CONFIG_CGROUP_PIDS` 关闭**，防止破坏 kABI 导致无限重启。
3. **One UI 7 PCIe / Wi-Fi 兼容补丁**：[`patches/002.of-address-match-qcom-pci-msm.patch`](patches/002.of-address-match-qcom-pci-msm.patch)
   - Linux 5.15.178+/5.15.189 的 `drivers/of/address.c` 引入 `default-flags` 匹配后，One UI 7 原厂设备树中 `/soc/qcom,pcie@1c00000`（`compatible = "qcom,pci-msm"`）缺少 `device_type = "pci"` 会误落入 `default-flags`，导致 PCIe 主桥内存窗口丢失、WCN7850 Wi-Fi 驱动（`cnss_pci`）无法分配 BAR 0。
   - 在 `of_bus_pci_match()` 中补充匹配 `of_device_is_compatible(np, "qcom,pci-msm")`（零 kABI 影响），同时兼容 One UI 7 与 One UI 8 设备树。
4. **One UI 7 四扬声器（`cs35l45`）ASoC TDM 兼容补丁**：[`patches/003.asoc-dai-tdm-slot-mask-compat.patch`](patches/003.asoc-dai-tdm-slot-mask-compat.patch)
   - Linux 5.15.189 在 `sound/soc/soc-dai.c` 的 `snd_soc_dai_set_tdm_slot()` 中开始检查 `snd_soc_xlate_tdm_slot_mask()` 返回值并在非零时直接返回 `-EINVAL (-22)`，导致 One UI 7 原厂 `machine_dlkm.ko` + `cs35l45` 四颗功放芯片全部初始化失败并静音。
   - 恢复 5.15.153/5.15.178 行为（忽略 `xlate_tdm_slot_mask` 返回值并继续调用 `set_tdm_slot`），零 kABI 影响，彻底恢复平板四扬声器外放。
5. **编译后自动校验**：[`scripts/verify-droidspaces-config.sh`](scripts/verify-droidspaces-config.sh) 在编译产出 `.config` 后逐项校验所有选项生效且未误开破坏 kABI 的选项。

## 刷入与回退提示

- 刷入前务必先备份当前可正常开机的 `boot.img` / `init_boot.img`。
- Release 内提供：
  - `TabS9_kernel-...-DS.zip`：AnyKernel3 卡刷包（TWRP / 内核刷写工具直接刷入）。
  - `Image`：原始内核镜像（可手动解包/重打包 `boot.img`）。
  - `defconfig-final.config`：本次构建的最终 `.config` 便于排查。

# OpenWrt PPE/NSS 固件构建

本仓库用于构建面向 **京东云无线宝 RE-SS-01** 的 OpenWrt 固件。固件以 Qualcomm PPE/NSS 硬件卸载支持为基础，通过 GitHub Actions 自动完成源码准备、软件包集成、编译和 Release 发布。

## 上游项目

本项目参考并基于以下上游项目构建，感谢原作者及相关开发者的持续维护：

| 项目 | 定位与用途 |
| --- | --- |
| [openwrt-ppe-nss](https://github.com/JuliusBairaktaris/openwrt-ppe-nss) | **OpenWrt 源码上游**。基于 OpenWrt 集成 Qualcomm PPE/NSS 硬件卸载支持，涉及路由/NAT、PPPoE、VLAN、桥接、SQM 及 NSS Wi-Fi 等功能。本仓库当前从其 `ppe-nss` 分支获取源码。 |
| [Qualcommax_NSS_Builder](https://github.com/JuliusBairaktaris/Qualcommax_NSS_Builder) | **固件构建方案参考**。提供面向 Qualcomm IPQ807x、IPQ60xx 平台的自动化构建实践，包括 GitHub Actions 构建流程、设备配置组织方式、软件包集成和固件发布流程。本仓库根据自身目标设备需求维护独立配置。 |

### 上游关系

- `openwrt-ppe-nss` 提供固件所使用的 OpenWrt 源码及 PPE/NSS 相关功能支持。
- `Qualcommax_NSS_Builder` 提供构建流程和设备配置方面的参考；本仓库并非其预编译固件的简单镜像，而是针对 **京东云无线宝 RE-SS-01** 维护自己的配置与自动化构建。
- 构建过程中还会使用 [nss-packages](https://github.com/JuliusBairaktaris/nss-packages) feed。具体源码分支及提交版本以每次构建工作流记录为准。

上游项目的源码、配置和构建脚本可能持续变化。本仓库会根据目标设备的兼容性和实际构建需求选择性同步或调整，不保证与上游保持逐文件同步。

## 本仓库做了什么

本仓库主要维护针对目标设备的构建配置和自动化流程，而不是独立维护一套 OpenWrt 内核源码：

- **设备配置**：`devices/jdcloud_re-ss-01/config` 保存 RE-SS-01 的内核及软件包配置。
- **软件包集成**：`scripts/packages.sh` 用于集成和更新额外的软件包。
- **设备文件覆盖层**：`devices/jdcloud_re-ss-01/files/`（如存在）中的文件会合并到固件根文件系统。
- **自动构建**：`.github/workflows/build.yml` 负责检出上游源码、准备 feeds、配置设备、编译固件并创建 GitHub Release。
- **仓库维护**：`scripts/` 中的脚本负责软件包统计、Release 清理和过期/失败 workflow run 清理。

## 构建方式

构建通过 GitHub Actions 手动触发：

1. 打开仓库的 **Actions** 页面。
2. 选择 **Build** 工作流。
3. 点击 **Run workflow** 启动构建。
4. 构建成功后，在 **Releases** 页面获取生成的固件文件。

当前工作流使用的主要构建输入：

- OpenWrt 源码：`JuliusBairaktaris/openwrt-ppe-nss`，分支 `ppe-nss`
- NSS feed：`JuliusBairaktaris/nss-packages`，分支 `ppe-nss`
- 目标设备：`jdcloud_re-ss-01`

每次 Release 会记录实际使用的 OpenWrt 和 NSS 源码提交 SHA，便于追溯构建版本。工作流会生成设备对应的 sysupgrade 固件；刷写前请确认设备型号和升级方式，并提前备份配置。

## 自定义配置

- 修改设备编译选项：编辑 `devices/jdcloud_re-ss-01/config`。
- 添加或调整预装软件包：编辑 `scripts/packages.sh`。
- 添加设备默认配置或文件：放入 `devices/jdcloud_re-ss-01/files/`。
- 调整构建、缓存和发布流程：编辑 `.github/workflows/build.yml`。

修改后提交到仓库，再从 Actions 页面手动运行 **Build** 工作流。

## 免责声明

本项目按现状提供，固件及其组件可能存在兼容性或稳定性问题。刷写固件存在设备无法启动、配置丢失等风险，请自行确认设备兼容性并承担操作风险。上游源码、软件包及固件组件分别遵循其各自的许可证。

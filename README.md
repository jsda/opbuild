# OpenWrt PPE/NSS 固件构建

本仓库用于构建面向 **京东云无线宝 RE-SS-01** 的 OpenWrt 固件。固件以 Qualcomm PPE/NSS 硬件卸载支持为基础，通过 GitHub Actions 自动完成源码准备、软件包集成、编译和 Release 发布。

## 上游项目

本项目基于以下上游项目构建，感谢原作者及相关开发者的维护：

| 项目 | 作用 |
| --- | --- |
| [openwrt-ppe-nss](https://github.com/JuliusBairaktaris/openwrt-ppe-nss) | OpenWrt 源码基础，提供 Qualcomm PPE/NSS 硬件卸载相关支持。本仓库当前使用 `ppe-nss` 分支。 |
| [Qualcommax_NSS_Builder](https://github.com/JuliusBairaktaris/Qualcommax_NSS_Builder) | 上游固件构建项目，提供设备配置、构建流程和固件集成方面的参考。 |

构建过程中还会使用 [nss-packages](https://github.com/JuliusBairaktaris/nss-packages) feed，并固定本次构建所使用的 NSS feed 提交，以便记录构建输入。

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

# Win顺 EasyTier 异地组网插件（`libo0118.easytier`）

基于 **C++20 / Qt 6.12 QML** 与官方 **EasyTier (`v2.7.1`) `easytier_ffi.dll` C ABI** 构建的 Win顺 原生异地组网插件。无需单独安装守护进程或切换外部 GUI，即可在 Win顺 搜索栏、系统托盘与独立管理界面中创建/启停组网实例、实时查看节点与路由拓扑、编辑原始 TOML、连接远程配置服务器并管理 VPN 入口。

## 核心功能

- **多组网实例全生命周期管理**：支持新增、编辑、启停、删除与持久化多个 EasyTier 组网配置，兼容向导表单与原始 TOML 编辑切换。
- **实时节点与事件监控**：周期性采集 `collect_network_infos` 状态，展示虚拟 IPv4、对等节点（Peers）、延迟、NAT 类型与组网事件流。
- **远程配置服务器客户端**：支持对接 EasyTier Config Server（`start_config_server_client` / `stop_config_server_client`），集中下发并托管远端组网。
- **局域网智能避让（按需自动启停）**：监听 Windows 网卡与路由变化，通过 `IP_UNICAST_IF` 强制走物理网卡（绕过 Wintun）探测上游内网锚点，并支持可选的信任网关 MAC / Wi-Fi SSID 白名单；在公司或家里已由路由器接管 EasyTier 时自动待机，切到车间/手机热点/外网后自动拉起组网，支持三态手动覆写。
- **搜索栏与托盘联动**：提供常驻系统托盘快捷菜单与自适应 Win顺 明暗/圆角主题的 QML 管理面板。

## 关键字与快捷操作

在 Win顺 搜索框中输入 `et`、`easytier`、`组网`、`异地组网`、`vpn` 或 `mesh` 加空格：

- **留空**：展示当前组网实例运行状态、快速启停操作以及打开管理界面入口。
- **输入筛选词**：如 `et office`、`et 10.126`，即时过滤匹配的组网实例或操作项。
- **快捷键**：
  - `Enter`：执行当前选中条目（启停组网或执行操作）
  - `Shift+Enter`：打开独立 QML EasyTier 管理界面

## 权限与安全说明

本插件运行在 `"sandbox": "normal"` 模式下（支持 Windows TUN 虚拟网卡提权创建），仅申请必要权限：

1. **`ui`**：呈现独立 QML 管理界面、TOML 编辑器及辅助弹窗，同步宿主 `appearance` 主题。
2. **`elevated`**：创建 Windows Wintun 虚拟网卡与系统路由表（`no_tun = true` 模式无需提权）。
3. **`network` / `network:listen`**：连接对等节点、监听 UDP/TCP/WG/WS 组网端口与远程配置服务器。
4. **`notifications`**：在组网异常、连接状态切换或操作完成时发送宿主通知。

## 运行依赖与共享 Qt 6.12 契约

- 本插件声明 `"qt": "host"` 与 `"qtVersion": "6.12.0"`，直接复用 Win顺 宿主自带的 Qt 6.12 运行时（`Qt6Core`、`Qt6Gui`、`Qt6Qml`、`Qt6Quick`）。
- **`.wsplugin` 安装包仅包含 `EasyTierPlugin.exe`、EasyTier 运行库/驱动（`easytier_ffi.dll`、`wintun.dll`、`Packet.dll`、`WinDivert64.sys`）及清单文档（共 10 个顶层文件）**，严格不包含任何 `Qt6*.dll`、`qt.conf`、`platforms/` 或外部 `qml/` 文件。
- 最低兼容 Win顺版本：`0.25.0`。

## GitHub Actions CI 构建与安装

推送到 GitHub 后，`.github/workflows/build.yml` 会在 `windows-2022` 上自动完成：

1. 使用 `ci/validate_manifest.py` 校验 `plugin.json` 与 `icon.png`；
2. 缓存并安装 Qt `6.12.0` MSVC2022 64-bit SDK；
3. 缓存或从 `EasyTier/EasyTier` (`v2.7.1`) 编译 `easytier_ffi.dll` 并收集 `wintun.dll`、`Packet.dll`、`WinDivert64.sys`；
4. 执行 `ci/build.ps1` 编译 `EasyTierPlugin.exe` 与 `easytier_tests.exe`，并运行 C++ 单元测试；
5. 执行 `ci/test_e2e.py` 在 `QT_QPA_PLATFORM=offscreen` 下通过真实 stdin/stdout NDJSON 校验全链路生命周期与 QML 加载；
6. 执行 `ci/package.py` 生成纯净的 `libo0118.easytier-<version>.wsplugin` 与 `.sha256` 校验文件。

本地安装已构建的插件包：

```powershell
ws plugin install .\dist\libo0118.easytier-0.1.0.wsplugin
ws plugin enable libo0118.easytier
```

## 开源协议

基于 **MIT License** 开源，详见 [LICENSE](LICENSE)。

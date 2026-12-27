<p align="center">
  <img src="assets/images/icon.png" alt="怼怼云" width="128" height="128" />
</p>

<h1 align="center">🌸 怼怼云 (DuiduiCloud)</h1>

<p align="center">
  <strong>怼怼云 · 节点连接中心专属客户端（macOS Apple Silicon &amp; Android arm64-v8a，基于 Bettbox / FlClash + Mihomo）</strong>
</p>

---

## ✨ 定制亮点

- **专属品牌与图标**：融入「怼怼云」美少女形象打造 macOS 原生圆角程序坞图标与 Android 自适应桌面图标，并独立设计「耳机 + 闪电」极简矢量状态栏 / 通知栏 / 快捷磁贴图标。
- **樱花粉 × 薄荷青轻奢主题**：复刻怼怼测速机器人与节点连接中心配色体系，默认启用樱花莓果粉（`#FF5C8A`）主色，并内置极速玫红、薄荷碧青、延迟天青、协议冰蓝等专属快捷色板。
- **完全独立共存**：独立包名（`uk.xiaduidui.duiduicloud`）、独立数据目录与后台核心进程，与 Surge、Bettbox 或 FlClash 互不干扰。
- **纯云端自动构建**：内置 GitHub Actions 流水线，推送 `v*` 标签或网页一键触发即可同时云端编译 macOS `.dmg` 与 Android `arm64-v8a` `.apk` 并发布到 Releases，支持软件内自动检查更新。

---

## 🛠️ 云端一键打包（macOS & Android）

1. **自动发版**：推送任意 `v*` 标签（如 `git tag v1.20.12 && git push origin v1.20.12`），GitHub Actions 将自动并行编译 macOS `.dmg` 和 Android `.apk` 并发布到 Releases。
2. **手动触发**：进入仓库 `Actions → Build DuiduiCloud (macOS & Android) → Run workflow`，可按需勾选构建 macOS / Android / Standard 版，或填写 `release_tag` 自动发版。
3. **Android 固定签名（推荐，用于免卸载覆盖更新）**：在仓库 `Settings → Secrets and variables → Actions` 配置 `KEYSTORE`（keystore.jks 的 Base64）、`KEY_ALIAS`、`STORE_PASSWORD`、`KEY_PASSWORD`；未配置时自动回退调试签名。

---

## 💡 首次安装说明

### macOS Apple Silicon
1. 从本仓库 **Releases** 页面下载最新 `DuiduiCloud-*-macos-arm64.dmg`，拖入「应用程序」文件夹（访达与程序坞中显示为 **怼怼云**）。
2. 因未签名商业开发者证书，首次打开若遇拦截，在终端执行一次即可：
   ```bash
   xattr -dr com.apple.quarantine /Applications/DuiduiCloud.app
   ```
3. 首次开启 TUN 虚拟网卡模式时，按系统提示输入本机密码授权即可。

### Android 手机（arm64-v8a）
1. 从本仓库 **Releases** 页面下载最新 `DuiduiCloud-*-android-arm64-v8a.apk` 安装即可（桌面与通知栏显示为 **怼怼云**）。
2. 首次启动连接时，允许系统的 VPN 权限授权即可使用。

---

## ❤️ 开源致谢与协议

本项目基于以下开源项目构建并遵循 **GPL-3.0** 协议开源：
- [Bettbox](https://github.com/appshubcc/Bettbox)
- [FlClash](https://github.com/chen08209/FlClash)
- [Mihomo (Clash.Meta)](https://github.com/MetaCubeX/mihomo)

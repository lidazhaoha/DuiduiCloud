# 🌸 怼怼云 __TAG__ (macOS & Android)

**怼怼云 · 节点连接中心专属客户端**，采用樱花粉 × 薄荷青轻奢视觉，基于开源项目 [Bettbox](https://github.com/appshubcc/Bettbox) / [FlClash](https://github.com/chen08209/FlClash) 与 [Mihomo](https://github.com/MetaCubeX/mihomo) 内核定制。

---

## 📦 下载安装

| 平台 | 架构 | 下载链接 |
| :--- | :--- | :--- |
| **macOS 12.0+** | Apple Silicon (M1 / M2 / M3 / M4) | [下载 DuiduiCloud-__VERSION__-macos-arm64.dmg](https://github.com/__REPO__/releases/download/__TAG__/DuiduiCloud-__VERSION__-macos-arm64.dmg) |
| **Android 7.0+** | arm64-v8a（主流安卓手机） | [下载 DuiduiCloud-__VERSION__-android-arm64-v8a.apk](https://github.com/__REPO__/releases/download/__TAG__/DuiduiCloud-__VERSION__-android-arm64-v8a.apk) |

---

## 💡 首次安装说明

### macOS（隔离属性放行）
因个人自编译版本未购买 Apple 商业开发者证书，首次拖入「应用程序」后如系统提示“已损坏”或“无法验证开发者”，任选以下一种方式放行即可（只需一次）：

1. 在终端执行一次：
   ```bash
   xattr -dr com.apple.quarantine /Applications/DuiduiCloud.app
   ```
2. 或在「访达 → 应用程序」中右键点击 **怼怼云** 选择「打开」，或在「系统设置 → 隐私与安全性」中点击「仍要打开」。

### Android（手机安装与更新）
1. 下载 `DuiduiCloud-__VERSION__-android-arm64-v8a.apk` 并允许安装未知来源应用即可安装（独立包名 `uk.xiaduidui.duiduicloud`，可与原版 Bettbox / FlClash 共存）。
2. 安装后可在「设置 → 关于 → 检查更新」直接拉取新版；如长期覆盖更新，建议在仓库 Actions Secrets 中配置固定 Android 签名密钥（`KEYSTORE` / `KEY_ALIAS` / `STORE_PASSWORD` / `KEY_PASSWORD`）。

---

## ❤️ 开源致谢与协议

本项目遵循 **GPL-3.0** 开源协议，衷心感谢上游开源项目：
- [Bettbox](https://github.com/appshubcc/Bettbox)
- [FlClash](https://github.com/chen08209/FlClash)
- [Mihomo (Clash.Meta)](https://github.com/MetaCubeX/mihomo)

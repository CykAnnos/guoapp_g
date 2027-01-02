<div align="center">

<img src="ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png" width="120" style="border-radius: 26px;" alt="Pikachu 影视 Logo">

# Pikachu 影视（Pikachu Video）

极简液态玻璃美学 · ColorOS / iOS 流体物理动效 · 全端独立影视应用

[![Release](https://img.shields.io/github/v/release/CykAnnos/guoapp_g?style=flat-square&color=f5b800&label=Latest%20Release)](https://github.com/CykAnnos/guoapp_g/releases)
[![License](https://img.shields.io/badge/license-GPL--3.0-3d4656?style=flat-square)](LICENSE)
[![Flutter](https://img.shields.io/badge/Flutter-3.47.9-02569B?style=flat-square&logo=flutter&logoColor=white)](https://flutter.dev)
[![Platforms](https://img.shields.io/badge/platform-Android%20%7C%20iOS%20%7C%20Windows%20%7C%20macOS-2667ff?style=flat-square)](https://github.com/CykAnnos/guoapp_g/releases)

[下载安装](#安装与下载) · [核心优化](#核心定制与优化亮点) · [默认站源](#内置站源与在线仓库) · [iPhone 6s 专属适配](#iphone-6s-与老机型专项优化) · [使用说明](#使用说明)

</div>

---

**Pikachu 影视** 是基于 [Xanerix/guoapp](https://github.com/Xanerix/guoapp) 深度定制与全面重构的 **Flutter + Go** 多端独立影视应用，原生支持 **Android、iOS、Windows、macOS、Linux** 及手机 / 平板 / 桌面 / 电视多形态交互。

在保留原架构高性能 Go 沙箱内核的基础上，本项目针对 **视觉美学、流体动效、中国大陆网络访问速度、纯净站源生态、坚果云 WebDAV 同步及 iOS 老机型（iPhone 6s）** 进行了全方位深度升级。

---

## 核心定制与优化亮点

### 1. 液态玻璃（Liquid Glass）全局 UI 与流体物理动效
- **全新极简电光金品牌视觉**：重绘全端 32 套电光金播放闪电图标，配套 Android 12+ 原生无边框 SplashScreen 欢迎启动页（自动适配浅色/深色主题，无双段闪烁）。
- **全局高斯模糊一体化**：发现页、追剧、历史、设置、外观、用户、网络、模块、下载页、播放器底部面板及系统对话框全面接入实时高斯模糊（`BackdropFilter`）顶栏、柔和主题光晕底色与通透毛玻璃卡片。
- **全新液态玻璃设置目录**：顶部用户英雄玻璃卡片 + 2×2 Bento 核心功能磁贴（外观 / 播放 / 下载 / 数据实时状态点）+ 发光渐变圆角图标徽章 + 清晰分区卡片。
- **苹果 / ColorOS 级流体动效**：
  - 统一弹簧物理引擎（`Motion.springFluid`），支持可打断页面转场、海报飞跃、底部 Dock 随视频平滑隐退。
  - **横屏无黑屏苹果风播放加载**：点开横屏影视/动漫直接进入横屏播放页并展示柔和模糊剧集封面 + 液态毛玻璃加载胶囊，彻底消除全黑屏转圈与跳切。
  - **竖屏短剧直出过渡**：移除繁琐旋转加载圈，以柔和模糊封面无缝切入视频画面。
  - **顶部 3 秒高斯模糊提示**：检查更新等通知改由顶部液态毛玻璃浮窗弹出，3 秒自动消退，瞬间返回绝不残留底部。
- **单页长使用条款**：去除繁琐逐条勾选与 15 秒倒计时，单页浏览一键「同意并继续」。

### 2. 中国大陆网络极速优化 & 封面防盗链修复
- **封面防盗链自动回退与断流重试**：遇到国内图床（豆瓣、字节、OSS/COS 等）返回 HTTP 403/401/406 自动切换无 `Referer` / 图床同源重试，弱网断流自动重试，大幅消除封面黑屏。
- **首屏海报 3× 爆发并发**：Go 封面并发槽 `8 → 24`、Dart 并发 `6 → 16` 并取消首屏 12 张封面人为等待延迟，滑动与首屏加载瞬间呈现。
- **多站源并发与长连接池扩容**：Go 全局请求并发 `3 → 8`，HTTP/TLS 长连接池扩容至 `128/32`，显著提升搜索、分类翻页与选集加载速度。
- **国内多镜像自动更新**：应用内「设置 › 关于 › 检查更新」内置多镜像自动回退，直接展示完整更新日志并提供一键加速下载；Android 端启用固定正式签名密钥，后续版本全部无感覆盖升级。

### 3. 坚果云 WebDAV 云同步 & 下载体验增强
- **坚果云 WebDAV 跨端同步**：内置配置引导，轻松在手机、平板、Windows 电脑间同步追剧、观看历史与偏好设置。
- **长按菜单一键下载 & Android 自定义下载目录**：海报长按 / 3D Touch 菜单直接支持「下载视频」，支持手动选择任意本地文件夹并自动按剧名归类子目录，下载完成自动封装为标准 `.mp4`。
- **Android 120Hz / 144Hz 满帧高刷解锁**：原生锁定设备最高刷新率，滑动跟手丝滑。

---

## iPhone 6s 与老机型专项优化

针对 **iPhone 6s（A9 双核 / 2GB 内存 / 3D Touch / Taptic Engine / iOS 15.5–15.8.x）** 进行了软硬件深度适配：
- **桌面 3D Touch 快捷入口**：在主屏幕重按 Pikachu 影视图标，一键直达「搜索影视」「观看历史」「我的追剧」「离线下载」。
- **应用内 3D Touch 压感 Peek & Pop**：重按任意影视海报，卡片随手指压力线性微缩并触发原生 Taptic Engine 轻/中度震动，达到峰值瞬间弹出液态玻璃快捷菜单（打开详情 / 收藏 / 下载）。
- **2GB 内存防杀后台 & A9 GPU 60 帧稳态调优**：通过 iOS 原生 `ProcessInfo` 自动识别 ≤2GB 内存 / 双核 / 低电量机型，自动收紧图片解码缓存至 36MB、海报解码宽度适配 240px（节省超 60% 显存）、封面并发调优至 8 路，并自适应调整高斯模糊半径，在保留毛玻璃质感的同时锁稳 60fps、不发烫、不闪退。

---

## 内置站源与在线仓库

- **开箱默认内置 5 大精选纯净站源**（全量 `adult: false`，屏蔽限制级内容）：
  1. **爱看机器人**（综合影视）
  2. **剧场 TV**（综合影视）
  3. **泰圈**（泰剧 / 影视）
  4. **樱花动漫**（中文动漫）
  5. **红果**（热门短剧 / 漫剧）
- **专属纯净在线仓库**：已接入 [CykAnnos/pikachu-modules](https://github.com/CykAnnos/pikachu-modules)，可在「我的 › 模块 › 在线仓库」一键安装更多精选日剧、韩剧、动漫与短剧源。
- **网址一键生成站源**：在「我的 › 模块 › 安装」中支持输入视频网站网址自动探测苹果 CMS / HTML 分类与简介、自动识别限制级标记并一键打包安装。

---

## 安装与下载

前往 [GitHub Releases](https://github.com/CykAnnos/guoapp_g/releases) 下载对应平台最新安装包：

| 平台 | 安装包 | 说明 |
| :--- | :--- | :--- |
| **Android 7.0+** | `guoapp-*-arm64-v8a.apk` | 固定正式签名，支持应用内「检查更新」直接覆盖升级 |
| **Windows 10/11 x64** | `guoapp-*-windows-x64-setup.exe` / `.zip` | 提供标准 `.exe` 安装包与绿色免安装便携 `.zip` |
| **iOS 15.5+（兼容 iPhone 6s）** | `guoapp-*-ios-unsigned.ipa` | 未签名 IPA，支持 **TrollStore（巨魔商店）** 永久免签，或用 **Sideloadly / AltStore / 爱思助手** 自签安装 |

---

## 使用说明

1. **首次启动**：单页滑动浏览使用条款后点击「同意并继续」，5 大默认站源自动就绪，打开「发现」即可直接观影。
2. **站源管理**：在「我的 › 模块」中自由开关、更新或从专属在线仓库安装新站源。
3. **跨端同步**：在「设置 › 数据」中配置坚果云 WebDAV，即可在手机与电脑之间无缝同步追剧与播放进度。
4. **应用内更新**：在「设置 › 关于 › 检查更新」中可查看每次版本的详细更新日志并一键加速下载升级。

---

## 致谢与许可

- 本项目基于 [Xanerix/guoapp](https://github.com/Xanerix/guoapp) 进行二次开发与深度优化。
- 遵循 **GPL-3.0** 开源协议，详见 [LICENSE](LICENSE)。

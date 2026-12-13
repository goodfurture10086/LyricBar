<div align="center">

<img src="assets/icon.png" width="112" height="112" alt="流光 App Icon" />

# 流光 · Liuguang

**为 macOS 菜单栏打造的 120fps Metal GPU 逐字歌词与原生 Liquid Glass 音乐浮卡**

[![Platform](https://img.shields.io/badge/macOS-13.0%2B%20%7C%20Tahoe%2026%20Liquid%20Glass-0A84FF?style=flat-square&logo=apple&logoColor=white)](https://www.apple.com/macos/)
[![Engine](https://img.shields.io/badge/Renderer-Metal%20120fps%20ProMotion-30D158?style=flat-square)](#核心特性)
[![Swift](https://img.shields.io/badge/Swift-5%20%7C%20Zero%20Dependencies-F05138?style=flat-square&logo=swift&logoColor=white)](#从源码构建)
[![License](https://img.shields.io/badge/License-MIT-8E8E93?style=flat-square)](LICENSE)

*零第三方依赖 · 纯净无胶囊菜单栏歌词 · CoreAudio 进程级真音频频谱 · 原生 Apple Liquid Glass*

</div>

---

## ✨ 核心特性

- **120fps ProMotion Metal GPU 逐字渲染**
  - 基于硬件 VSync（`CVDisplayLink`）+ 独立字符图集（Isolated Glyph Atlas）+ 双缓冲零拷贝 `IOSurface`，在菜单栏中直接呈现高帧率光学逐字动效；暂停时自动停止刷新，静息 CPU 占用接近 `0%`。
  - 菜单栏保持纯净无边框文字，不遮挡桌面、不弹侵入式悬浮窗。
- **8 种字体物理流动形态（Kinetic Typography）**
  - 不再只是呆板的静态填色，每个字符都有独立的 GPU 变换与邻字物理联动，并支持「轻柔 / 标准 / 明显」动态幅度调节。
- **8 种 Metal GPU 光学换句转场**
  - 焦外上浮、呼吸景深、光幕揭晓、涟漪折射、墨韵渐显、棱镜转场、星尘消散、薄雾溶解；控制工坊内置 120fps 实机 Metal 预览台，点选即所见。
- **原生 Apple Liquid Glass 交互体验（macOS 26+）**
  - 悬停播放卡采用系统原生 `NSGlassEffectView` **双岛液态玻璃布局**（主歌词玻璃容器 + 独立悬浮液态播控岛），支持真实桌面壁纸折射与「均衡 `.regular` / 晶莹 `.clear`」双材质切换。
  - 控制工坊采用原生 `GlassEffectContainer` + `.glassEffect()` + `glassEffectID` 流体形变导航与交互玻璃控件（macOS 13–15 自动优雅降级为系统毛玻璃）。
- **单进程真音频频谱律动（macOS 14.2+）**
  - 通过 CoreAudio Process Tap 仅采集酷狗音乐单进程音频，使用 Accelerate FFT 实时提取 5 频段声学能量驱动声浪律动与字间推力——无需安装虚拟声卡，不录音、不联网。
- **酷狗音乐本机 KRC 逐字解析与 PLL 丝滑时钟**
  - 只读读取本机酷狗 KRC 歌词缓存并保留精确逐字时间轴，配合锁相环（PLL）进度估算消除整秒跳变，支持 `±1.00s`（步进 `0.02s`）实时时间微调。

---

## 🎨 动效一览

### 字体流动形态（8 种）

| 形态 | 视觉与音乐联动特点 |
| :--- | :--- |
| **行云流现** | 字符在唱到前 `0.62s` 顺歌声从流光中滑入、回正并由柔焦收清晰，整句随旋律涌现 |
| **呼吸字距** | 正在演唱的字符微扩时弹性推开左右邻字，同时保持浅景深移轴对焦 |
| **行草风骨** | 根据 KRC 真实音节快慢自动调整笔势斜切与径向晕墨（快唱疾书、长音沉稳） |
| **琉璃翻折** | 字符绕 Y 轴 3D 光学翻牌，翻至侧棱时掠过克制的琉璃镜面高光 |
| **潮汐画卷** | 液面自下而上平滑浸润抬升，伴随极细柔光液面边缘如画卷铺展 |
| **引力纵波** | 纵向弧线微浮 + 横向疏密波 + 顺坡微倾构成的丝绸行进波 |
| **剧场光针** | 舞台追光明暗场，120fps 弹簧阻尼细光针精准追踪发声点 |
| **声浪共鸣** | 绑定酷狗真实音频 FFT 能量，鼓点与人声峰值实时推动邻字呼吸 |

### 换句过渡效果（8 种）

`焦外上浮` · `呼吸景深` · `光幕揭晓` · `涟漪折射` · `墨韵渐显` · `棱镜转场` · `星尘消散` · `薄雾溶解`

---

## 🚀 安装与使用

### 系统要求

- **macOS 13.0+**（推荐 **macOS 26 Tahoe** 及以上以体验原生 Apple Liquid Glass；**macOS 14.2+** 支持 CoreAudio 进程级真音频频谱）
- **酷狗音乐 macOS 版**（`com.kugou.mac.Music`）

### 方式一：下载 Release（推荐）

1. 前往 [Releases](../../releases) 下载最新 `Liuguang-macOS-arm64-v*.zip` 并解压，将应用拖入 `/Applications`。
2. 打开应用后，按住 `⌘` 可自由拖动菜单栏歌词的位置；鼠标悬停在歌词上即可弹出液态玻璃播控浮卡，点击浮卡右上角滑杆图标打开控制工坊。

### 方式二：从源码构建（零第三方依赖）

仅需 macOS Command Line Tools（无需完整 Xcode，也不需要 Homebrew / CocoaPods）：

```bash
git clone https://github.com/goodfurture10086/LyricBar.git
cd LyricBar

# 运行单元测试与配置校验
./check.sh

# 编译并签名到 build/Refined/LyricBar.app
./build.sh

# 或一键编译、替换安装到 /Applications 并启动
./update.sh

# 生成可分发的 Release 压缩包（输出至 dist/）
./package.sh
```

> 也支持直接用 Xcode 打开 `LyricBar.xcodeproj` 编译运行。

---

## 🔒 权限与隐私说明

| 权限 | 是否必需 | 用途说明 |
| :--- | :--- | :--- |
| **辅助功能（Accessibility）** | 必需 | 读取酷狗音乐主窗口底部的歌名、歌手与播放进度，并触发酷狗原生「上一曲 / 播放暂停 / 下一曲」菜单命令。首次使用需在「系统设置 → 隐私与安全性 → 辅助功能」中手动启用。 |
| **系统音频录制（仅进程音频）** | 可选 | 仅在开启「真实音频频谱律动」时，使用 CoreAudio Process Tap 读取酷狗单进程音频做实时本地 FFT 频谱分析；关闭该开关后自动切换为 KRC 节奏推导，完全不请求音频权限。 |

- **100% 本地运行**：不发起任何网络请求，不上传歌词、歌单或音频数据；仅只读访问本机酷狗 `kgLyric` 缓存目录。

### 推荐：创建本机固定签名（开发重建不掉辅助功能权限）

临时签名在部分系统更新后可能导致辅助功能授权需重新勾选。推荐一次性在 **钥匙串访问 → 证书助理 → 创建证书** 中创建名为 `LyricBar Local Signing` 的自签名「代码签名」证书并设为始终信任，`./build.sh` 会自动识别并使用它签名；也可通过环境变量指定证书：

```bash
CODESIGN_IDENTITY="Apple Development: Your Name" ./build.sh
```

---

## 🧱 项目结构

```text
├── Sources/
│   ├── App.swift                 # 应用入口、菜单栏状态项、悬停交互与控制工坊窗口
│   ├── MetalLyricRenderer.swift  # 120fps Metal 自定义着色器、独立字符图集与零拷贝 IOSurface 管线
│   ├── Views.swift               # CVDisplayLink 硬件同步画布、8 种逐字物理形态与 Liquid Glass 控制工坊
│   ├── FloatingPanels.swift      # 原生 NSGlassEffectView 双岛悬停玻璃卡、黑胶唱片与弹簧物理动画
│   ├── AudioTap.swift            # macOS 14.2+ CoreAudio 单进程音频 Tap 与 Accelerate 5 频段 FFT
│   ├── Kugou.swift               # 酷狗 AX 播放器扫描、PLL 丝滑进度时钟与本机 KRC 逐字解码
│   └── Playback.swift            # 播放快照模型、8 套精选主题预设与偏好持久化
├── Tests/
│   └── PlaybackChecks.swift      # 生命周期休眠恢复、逐字时间轴与控制状态回归测试
├── Resources/AppIcon.icns        # 液态玻璃风格应用图标
├── build.sh / check.sh / update.sh / package.sh
└── LyricBar.xcodeproj
```

---

## 📄 开源许可与致谢

- 本项目基于 [MIT License](LICENSE) 开源。
- 部分辅助功能扫描与进度估算逻辑改编自 [CloudLyrics-for-macOS](https://github.com/hellomyonly55/CloudLyrics-for-macOS)（MIT），详见 [THIRD_PARTY_NOTICES.txt](THIRD_PARTY_NOTICES.txt)。

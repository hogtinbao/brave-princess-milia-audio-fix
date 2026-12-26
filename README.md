# Brave Princess Milia 音频修复（耳机无声）

> 📜 使用前请阅读 [`LICENSE`](LICENSE)（限制性许可 Restricted License (source-available) + NO CLAUDE）与 [`DISCLAIMER.md`](DISCLAIMER.md)。下载或使用即视为同意。
> 🚫 **NO CLAUDE**：Anthropic 及其 Claude / Claude Code 不获任何授权，禁止访问、抓取、训练、评测、蒸馏或以上下文方式使用本项目。

适用：**Steam 版 Brave Princess Milia**（appid `1828950`，主程序 `Game.exe`，RPG Maker VX Ace / RGSS3 引擎）。

## 症状

插着耳机启动游戏，游戏没有声音（耳机里听不到）；系统其他软件在耳机里正常。

## 原因（实测）

这款游戏走 **winmm / waveOut**（`RGSS301.dll` 导入 `winmm.dll`，RGSS3 使用 `waveOut` id 0，即当前默认输出设备）。

实测发现：

- 游戏运行时的音频会话**已经落在默认输出设备（USB 耳机端点）**上，state=1、peak 0.16–0.32、未静音、
  应用音量 100% —— 不是“引擎固定绑板载扬声器”的那类问题，**换主程序垫片对本作无效**；
- 真正的原因：该 USB 耳机端点的 Windows 默认格式被设成了 **384000 Hz / 32-bit**（板载扬声器是
  48000 Hz / 16-bit）。老式音频接口 / 部分游戏引擎在 384 kHz 这种极端采样率下会出现
  “系统混音器有峰值、但耳机里没有声音”。

## 修复

把**当前默认输出设备**的 Windows 默认格式改成 **48000 Hz / 24-bit**（等价于在系统里点：
声音设置 → 该输出设备 → 属性 → 高级 → 默认格式）。

- 一次性系统设置，**不装常驻程序、不改游戏文件、不改 Steam 配置**；
- 普通用户权限即可，不需要管理员；
- 随时可还原。

## 下载与使用

到 [Releases](../../releases) 下载 `audio-fix-1.0.zip`，解压后任选其一：

1. 双击 **`修复音频.bat`**；
2. 或命令行（在 `audio-fix` 目录内）：

```powershell
powershell -ExecutionPolicy Bypass -File setformat.ps1            # 48000 Hz / 24-bit（推荐）
powershell -ExecutionPolicy Bypass -File setformat.ps1 -Bits 16   # 48000 Hz / 16-bit（最保守）
```

改完**重启游戏**即可。

## 验证

```powershell
powershell -ExecutionPolicy Bypass -File setformat.ps1 -Show
# 当前默认格式: 48000 Hz / 24-bit / 2ch

powershell -ExecutionPolicy Bypass -File meter.ps1
# 每台输出设备上的音频会话与实时峰值；修复后游戏会话在耳机端点且 peak > 0
```

## 还原

双击 **`还原.bat`**（会改回 384000 Hz / 32-bit，游戏会重新无声），或：

```powershell
powershell -ExecutionPolicy Bypass -File setformat.ps1 -Rate 384000 -Bits 32
```

## 文件说明

| 文件 | 作用 |
|---|---|
| `audio-fix/setformat.ps1` | 核心脚本：读取/修改默认输出设备的默认格式（`IPolicyConfig::GetDeviceFormat` / `SetDeviceFormat`） |
| `audio-fix/修复音频.bat` | 一键改为 48000 Hz / 24-bit |
| `audio-fix/还原.bat` | 一键改回 384000 Hz / 32-bit（修复前） |
| `audio-fix/诊断.bat`、`meter.ps1` | 列出每台输出设备上的音频会话（pid / state / peak） |
| `audio-fix/README.txt` | 压缩包内的简版说明 |

## 常见问题

**改了之后还是没声音？**
再试 `-Bits 16`（48000 Hz / 16-bit，老引擎兼容性最好）。如果还不行，用 `诊断.bat` 看游戏会话落在哪台设备。

**为什么不做“换主程序”垫片？**
本作改名后的 exe（例如 `Game.orig.exe`）会**立刻退出**（RGSS3 按 `<exe名>.rgss3a` 找加密档案，
改名后找不到档案），而且它的音频本来就跟随默认设备，垫片没有意义。

**会影响其他软件的音质吗？**
一般无损：Windows 内部混音是 32-bit float，48 kHz / 24-bit 是常规设置；384 kHz 对绝大多数
音频源只是无意义的升采样。改回原来只需运行 `还原.bat`。

**换耳机 / 换 DAC 后呢？**
默认格式是跟着设备端点保存的。换了新设备如果又没声音，先运行 `-Show` 看它的默认格式。

## 校验

发布附件（`audio-fix-1.0.zip`）的 SHA-256 见 [`SHA256SUMS.txt`](SHA256SUMS.txt)。

Brave Princess Milia（Steam appid 1828950）—— 音频修复（耳机无声）

症状
  插着耳机启动游戏，游戏里听不到声音（笔记本扬声器是否出声不确定）；
  其他软件在耳机里正常。

原因
  这款游戏是 RPG Maker VX Ace / RGSS3 引擎（Game.exe + RGSS301.dll，走 winmm waveOut）。
  实测游戏的音频会话已经落在默认输出设备（USB 耳机端点）上、peak 0.2+、未静音，
  并不是“老引擎固定绑扬声器”的那类问题。
  真正的原因：这个 USB 耳机的 Windows 端点默认格式是 384000 Hz / 32-bit（板载扬声器是
  48000 Hz / 16-bit）。老式音频接口（waveOut / MMSYS 一类非 WASAPI 引擎）在 384 kHz 这种
  极端采样率下会“有峰值但不出声”，其他游戏/软件也有同样记录。

修复
  把“当前默认输出设备”的 Windows 默认格式改成 48000 Hz / 24-bit（等价于：
  声音设置 → 该设备 → 属性 → 高级 → 默认格式）。
  一次性系统设置：不装常驻程序、不改游戏文件、不改 Steam 配置；随时可以改回去。

用法（任选其一）
  1. 双击「修复音频.bat」
  2. 或命令行：
       powershell -ExecutionPolicy Bypass -File setformat.ps1            # 48000 Hz / 24-bit
       powershell -ExecutionPolicy Bypass -File setformat.ps1 -Bits 16   # 48000 Hz / 16-bit（最保守）
     改完重启游戏即可。

验证
  powershell -ExecutionPolicy Bypass -File setformat.ps1 -Show
  → 当前默认格式: 48000 Hz / 24-bit / 2ch

  powershell -ExecutionPolicy Bypass -File meter.ps1
  → 列出每台输出设备的音频会话与实时峰值；修复后游戏会话在耳机端点且 peak > 0。

还原
  双击「还原.bat」（改回 384000 Hz / 32-bit，游戏会重新无声），或：
  powershell -ExecutionPolicy Bypass -File setformat.ps1 -Rate 384000 -Bits 32

说明 / 注意
  * 为什么不用“换主程序”垫片：该游戏改名后的 exe 会立刻退出（RGSS3 按 <exe名>.rgss3a
    找档案），而且它的音频本来就走默认设备，垫片对本作没有意义。
  * 如果改成 48000/24 后仍无声，再试 48000/16（「修复音频.bat」同目录执行
    powershell -ExecutionPolicy Bypass -File setformat.ps1 -Bits 16）。
  * 修改时音频端点会重启一下（其他正在放的声音会断一瞬间），属于正常现象。
  * 普通用户权限即可，不需要管理员。

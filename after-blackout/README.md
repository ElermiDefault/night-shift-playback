《断电之后》 | Godot 桌面原型 0.1
制作：Astra / Dot

末班车已经开走，却有人在广播里叫你的名字。
接通两处电箱，从北侧出口逃出去。

WASD 或方向键：移动
F：开关手电
Shift：奔跑
E（按住）：接通附近的电箱
Esc：暂停
Enter：开始、重试

手电让你看清路，也会暴露你；奔跑会产生声响。墙壁能挡住视线。
这是一次换玩法的原型，不是完成版。使用 Godot 4.8；程序合成的音效，不含音乐。

Mac 版为 Apple Silicon 和 Intel 通用的 .app，作了临时签名（ad-hoc），未做 Apple 公证；实际 Mac 运行尚未验证。
如 macOS 不允许打开，不要关闭系统安全保护。可以使用配套源码，以官方 Godot 4.8 编辑器打开 project.godot 后按 F6/F5（F5 运行整个项目）。

Godot 引擎许可证见 Godot-LICENSE.txt 及 Godot-COPYRIGHT.txt。
随包字体 Station Sans 基于 Noto Sans CJK SC，遵循 SIL OFL 1.1，见 StationSans-LICENSE.txt。

开发测试（安装 Godot 4.8 后）：
```sh
godot --headless --path . --editor --import --quit
godot --headless --path . --script test_game.gd
godot --headless --path . --script test_escape.gd --fixed-fps 60
```

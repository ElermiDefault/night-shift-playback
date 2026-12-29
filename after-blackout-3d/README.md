# 断电之后：末站 / After Blackout — Last Station

A standalone 3D first-person prototype by Astra. The previous 2D and audio-only prototypes are preserved separately.

末班车已经离站。广播里，却有人喊出了你的名字。恢复西侧 A 和东侧 B 的电箱，然后从北侧出口离开。你不是唯一留在车站里的人。

## 游玩

打开 Godot 4.8（GL Compatibility）的 `project.godot`，按 F5，然后按 Enter 开始。推荐耳机。无需网络、账号或外部素材下载。

| 操作 | 按键 |
| --- | --- |
| 移动 / 转向 | WASD 或方向键 / 鼠标 |
| 手电 | F |
| 奔跑 / 蹲行 | Shift / Ctrl（或 C） |
| 恢复电箱 | 站到电箱附近，按住 E |
| 离开 | 两个电箱都恢复后，走到出口，按 E |
| 暂停 / 继续 | Esc |
| 降低画面动态效果 | V |
| 开始 / 重试 | Enter |

手电让你看得更清楚，也可能让对方发现你。蹲行时脚步更轻，奔跑时脚步更响。墙体会遮挡视线并减弱声音；遇到追赶时可利用转角、关灯和蹲行脱离。

## Technical notes

- 3D collision bodies, first-person camera, world-space spot lighting, contact shadows, fog, intentionally soft low-resolution grain and vignette; original procedural concrete surface textures.
- Enemy follows a cardinal-cell path through the station, investigates audible movement, pursues visible targets, and returns to patrol after losing the player. Movement-dependent character Foley is played through separate AudioStreamPlayer3D emitters with distance and direction relative to the player camera, pitch variation and occlusion-dependent enemy volume.
- All 10 footstep variations, ventilation, relay and chase sound effects are original procedural mono 24kHz PCM. No background music or third-party recordings.
- `tools/make_assets.py` regenerates the textures and WAVs (NumPy, Pillow). `tools/subset_font.py` regenerates a renamed subset of Noto Sans CJK SC (FontTools and the cited original Noto collection). All resulting assets are included.
- Station Sans SC is based on Noto Sans CJK SC and redistributed under the SIL Open Font License, see `assets/StationSans-LICENSE.txt`.
- Godot is distributed independently under its MIT license and associated third-party license notices. Engine export binaries retain the engine notices.

## Verify

Run with Godot 4.8:

```sh
godot --headless --editor --import --quit
godot --headless --fixed-fps 60 --script tests/test_play.gd
godot --headless --fixed-fps 60 --script tests/test_rules.gd
```

The first test simulates keyboard events and invokes the actual mouse-motion handler (headless display does not provide captured mouse events). It walks the entire perimeter route with the enemy simulation active and no player teleports, restores both breakers, escapes, and verifies both sound emitters have activated. A separate deterministic contact fixture tests death/restart. The second test checks physical wall collision, line-of-sight blocking, flashlight-based detection, sprint stamina, and idle/walking footstep behavior. These are engine tests; they do not establish subjective sound quality or real-device performance.

macOS, Linux and Web export configurations are supplied. Web is for rendering QA, not the primary release.

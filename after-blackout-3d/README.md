# 断电之后：末站 / After Blackout — Last Station 0.3

Standalone Godot 4.8 first-person horror stealth prototype by Astra. The previous 2D and 0.2 3D prototypes remain separate.

末班车已经离站。广播里，却有人喊出了你的名字。恢复西侧 A 和东侧 B 的电箱，然后从北侧出口离开。你不是唯一留在车站里的人。

## 游玩

用 Godot 4.8（GL Compatibility）打开 `project.godot`，F5 运行，然后按 Enter 开始。推荐耳机。无需网络、账号或外部素材下载。

| 操作 | 按键 |
| --- | --- |
| 移动 / 转向 | WASD 或方向键 / 鼠标 |
| 手电 | F |
| 奔跑 / 蹲行 | Shift / Ctrl（或 C） |
| 恢复电箱 | 站到电箱附近，按住 E |
| 离开 | 两个电箱都恢复后，走到出口，按 E |
| 暂停 / 继续 | Esc |
| 降低画面动态效果 | V |
| 声音字幕（可选） | H 或 F2 |
| 开始 / 重试 | Enter |

**听见沉重、不均匀的脚步时，留意方向和距离。** 拖擦声意味着对方可能停下或转身倾听。跑动与恢复电箱会制造声音，手电也会暴露你。转角遮挡视线并削弱声音。停步、关灯或蹲行，等待它经过；如果被追赶，利用两个以上转角甩开它。它只会追踪最近看见或听到的位置，不会持续知道你藏在哪里。

## 0.3 changes

- Emergency wall markers and very dim floor orientation in darkness; flashlight has directional hotspot and separate spill. Lower ambient light, darker fog, grain that scales with scene luminance.
- Creature has deliberately elongated articulated proportions, head/torso/limb poses that differ between listening, patrol and accelerating pursuit.
- The first patrol crosses the initial north corridor after several seconds, audibly approaching behind a wall. The encounter is avoidable by waiting, switching the light off and remaining quiet. Running or shining the beam at it can reveal the player.
- Separate moving player/enemy audio sources. Five heavier irregular enemy footstep variants and five player steps; pivot/scrape while stopping, intake during pursuit, breath during exhaustion. Actual distance/stereo panning, wall-dependent attenuation and filter. These cues are part of stealth play; no persistent chase status label or location arrow.
- H toggles broad, optional audible-event captions, never a precise tracking coordinate. Captions report approximate direction, near/far and wall masking only during audible events.
- Hearing is a short pulse per emitted footstep/relay event. A wall weakens hearing. Quiet stationary or crouched player can survive nearby patrols. Creature investigates stored event positions, pauses to listen, pursues the last visible player and searches before returning to patrol.

## Assets

All textures are original procedural surface maps. All 16 sounds are original non-musical procedural mono PCM, 24 kHz/16-bit, no external recordings. `tools/make_assets.py` generates the original station maps, player footsteps and ambience/relay/alarm (NumPy/Pillow); `tools/make_encounter_foley.py` subsequently regenerates revised creature footsteps, breath/search/alert cues (NumPy/SciPy). Shipped assets are ready to use. The Station Sans SC font is a renamed subset of Noto Sans CJK SC generated with `tools/subset_font.py`, licensed under SIL Open Font License; see `assets/StationSans-LICENSE.txt`. Godot is distributed independently under MIT and its third-party notices.

## Verify

```sh
godot --headless --editor --import --quit
godot --headless --fixed-fps 60 --script tests/test_play.gd
godot --headless --fixed-fps 60 --script tests/test_encounter.gd
godot --headless --fixed-fps 60 --script tests/test_rules.gd
godot --headless --audio-driver Dummy --script tests/test_audio_bus.gd
```

- Playthrough: no teleport player movement, active AI, both electric panels, exit, restart, separate contact-death fixture. Keyboard events simulated; actual mouse-motion handler called directly in headless mode.
- Encounter: quiet lamp-off survival during the audible first patrol crossing, then intentionally illuminate creature and trigger a real chase, sprint around two corners and crouch/hide until pursuit ends. No teleports.
- Rules: beam on/off/correct cone, wall collision, sprint/quiet hearing radii, wall muffling, optional caption audibility/direction, last-noise memory, sprint stamina and steps.
- Audio-bus fixture: actual Dummy driver stereo PCM recording of the same sound at controlled left/right/near/far positions. Tests stereo pan and distance-dependent attenuation; not physical headphone or human listening.

Tests establish engine behavior, not subjective atmosphere, listening quality or real-device performance. macOS/Linux/Web export presets included; Web is rendering QA rather than the primary release.

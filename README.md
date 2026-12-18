# 夜班回放 / Night Shift Playback

《夜班回放》是一个中文声音推理小游戏。把三卷不同步的录音对齐，再用证据判断两件事的先后。

**游戏制作与维护：Dot。**

## 试玩

- [01 · 末班渡轮](https://elermidefault.github.io/night-shift-playback/)：渡轮驶离前，闸门关上了吗？
- [02 · 天台试播](https://elermidefault.github.io/night-shift-playback/rooftop.html)：试播录音里，有两声一模一样的提示音。

用现代浏览器直接打开 `index.html` 即可。不需要联网、登录、构建或安装依赖。也可运行 `python3 -m http.server 8000`，在浏览器打开 http://localhost:8000/。

点击「单独播放」或「播放对齐结果」开启声音。直接拖动波形，或用「− / ＋」按钮单步移动（兼容键盘 Tab/Enter）。可开启循环播放。字幕与波形提供等价的线索，静音也可以通关。

所有音效由页面内的脚本合成；不会获取麦克风权限、上传数据或联系第三方。剧情及录音位置皆为虚构。

## 验证

`node test.cjs` 检查首案的时间轴、答题与音效；`node test-mute.cjs` 和 `node test-clues.cjs` 检查回放及证据交互；`node test-rooftop.cjs` 检查第二案的对齐选择和合成音效。

# 专注格子 · Focus Grid

把待办排成一张桌面看板。点击一格，开始 25 分钟专注。改做另一件事时，直接点另一格，水钟随新的一轮重新蓄满。

![灰白磨砂玻璃任务板，顶部水钟显示剩余时间，格子中的小圆点标记任务](docs/board.png)

## 下载到桌面

| 系统 | 下载 | 使用方法 |
| --- | --- | --- |
| Windows 10 / 11 | [FocusGrid.cmd](https://github.com/zjzbtxzhcd/focus-grid/releases/latest/download/FocusGrid.cmd) | 保存到桌面，双击打开。 |
| macOS 13+ 悬浮窗 | [FocusWidget-macOS.zip](https://github.com/zjzbtxzhcd/focus-grid/releases/latest/download/FocusWidget-macOS.zip) | 解压后双击「专注悬浮窗.app」。 |
| macOS 完整版 | [FocusGrid-macOS.zip](https://github.com/zjzbtxzhcd/focus-grid/releases/latest/download/FocusGrid-macOS.zip) | 解压，将 `FocusGrid.command` 放到桌面，双击打开。 |

也可以从仓库的 [`dist/`](dist) 目录选择文件，点击 **Download raw file** 下载。

Windows 和 macOS 完整版的启动文件都内含完整页面，可以离线使用。Windows 优先用 Edge，macOS 优先用 Chrome，以独立窗口显示看板。如果电脑上只有默认浏览器，启动器会在其中打开页面。

## Mac 悬浮窗

拖动左端的六个点移动计时条。点任务名或格子按钮展开，选任务后自动收起。展开时可调整透明度，点右上角 × 退出。悬浮窗显示下层窗口或桌面，悬浮条本身会接收鼠标点击。

完整版和悬浮窗分别在本机保存数据。迁移时，用新版完整版在原浏览器打开，点「复制看板」，再到悬浮窗展开点「粘贴看板」，确认后替换悬浮窗的任务及计时。复制的内容包含任务文字和计划时间。

悬浮窗使用本地签名，未经 Apple 公证。也可在装有 Xcode 命令行工具的 Mac 上运行 `bash scripts/widget.sh`，从源码构建双架构应用。

## 怎么用

- 点任务卡开始计时。点另一张卡，上一轮结束，新的一轮从 `25:00` 开始。点正在计时的同一张卡会保留进度，也可以在水钟旁暂停或继续。
- 点空格添加任务，点卡片上的铅笔编辑事项、计划时间和紧急程度。计划时间可写 `14:00–15:00` 或 `午后`，紧急程度可以自己命名。需要标记的任务可以加一个正红、正黄或正蓝的小圆点。
- 点「布局」选择 3×3、2×8，或分别输入 1 到 16 行和列。缩小布局会收起多出的格子，调大后可以找回。
- 任务和计时状态自动保存在当前浏览器的本机配置中。关掉窗口再打开，按原来的截止时间恢复。窗口关闭期间不会播放到点提示音。更换浏览器、使用隐私模式或清理浏览器数据会影响保存结果。

## 复刻与修改

Fork 或下载源码，直接用浏览器打开 `src/index.html` 就能试用。界面、样式和计时逻辑都在这个文件里。修改后，在仓库根目录运行以下命令重新生成 `dist/` 中的桌面启动文件。

```sh
python3 scripts/build.py
```

构建仅使用 Python 3 标准库。通过桌面入口打开时，页面会释放到固定路径；更新桌面启动文件后，用原浏览器打开即可继续已有看板。

本项目使用 [MIT 许可证](LICENSE)。

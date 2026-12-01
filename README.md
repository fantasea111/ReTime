<a href="assets/icon.svg"><img src="assets/icon.png" width="92" height="92" alt="时溯图标，白底上的黑色表盘、水波和指针"></a>

# 时溯 Shisu

时溯是一款 macOS 桌面提醒应用。把「明天 09:30 开会」写进半透明小窗，按回车保存。做完一件，下一件就来到清单前面。

<img src="assets/screenshot.png" width="396" alt="时溯的半透明清单，左侧是时间，右侧是事项和完成按钮">

## 安装

使用 macOS 13 或更新版本。Universal 2 发布包同时包含 Apple 芯片和 Intel 版本。

1. [下载时溯 1.2.2 预览版（Mac ZIP）](https://github.com/fantasea111/ReTime/releases/download/v1.2.2/Shisu-1.2.2-macOS-universal.zip)。如需校验，另存[同一发行版的 SHA-256 校验文件](https://github.com/fantasea111/ReTime/releases/download/v1.2.2/SHA256SUMS.txt)，在下载目录运行 `shasum -a 256 -c SHA256SUMS.txt` 校验文件。
2. 解压，将「时溯.app」拖入「应用程序」，双击打开。运行期间可从程序坞、菜单栏或屏幕侧签回到清单。

1.2.2 预览包使用 ad hoc 临时签名，尚未经过 Apple 公证。从网络下载时 macOS 可能限制打开；也可以按下方步骤从源码构建。本版的首次打开步骤见[预览版发布说明](https://github.com/fantasea111/ReTime/releases/tag/v1.2.2)。

## 日常使用

| 想做什么 | 操作 |
| --- | --- |
| 记会议或工作 | 输入「下午三点半开会」「周五 15:00 复盘」或纯事项名称。确认输入框上方的时间，再按回车。 |
| 快速补记 | 窗口在前台时按 ⌘N，继续上次未提交的草稿。 |
| 改期、稍后、撤销 | 点时间或事项名称编辑。到点行可直接完成或推迟 10 分钟，误操作时点下方的「撤销」。 |
| 让出桌面空间 | 拖动顶栏调整位置；使用顶栏按钮切换紧凑模式或收进侧边。点侧签或程序坞图标展开。 |
| 调整可读性 | 打开「桌面设置」调整背景不透明度、窗口置顶和停靠方向。 |

首次保存定时事项时可授权 macOS 通知。系统横幅和声音遵循你的通知与专注模式设置。应用会向系统预排最近的 60 项，并在运行时补充后续事项。应用运行期间也可在窗口中处理到点提醒。

## 数据与升级

事项和偏好保存在本机。应用使用系统本地通知，无账号、云端同步或分析 SDK。事项文件在 `~/Library/Application Support/Qishi/reminders.json`。

从旧名「栖时」升级时，先退出旧版，再打开「时溯」。新版沿用原应用标识、数据目录和已登记提醒的标识，事项、窗口偏好和草稿可直接接续。请避免同时运行两个版本。

## 从源码运行

在装有 Xcode 或 Xcode Command Line Tools 的 Mac 上，从仓库根目录运行。项目使用 Swift、AppKit 和 SwiftUI，构建依赖均随 Apple 工具链提供。

```sh
./pack/build.sh
open build/时溯.app
```

```sh
./scripts/test.sh
./scripts/release.sh
```

测试覆盖时间解析、排序、本地保存、并发写入、撤销、桌面窗口几何与通知状态。发布脚本生成 Universal 2 应用压缩包和 SHA-256 校验文件。图标、菜单栏模板及全部尺寸的 ICNS 可由 `pack/make_icon.swift` 重新生成。

[查看发布、签名与公证步骤](docs/RELEASING.md)

## 开源许可

本项目采用 MIT 许可证。欢迎下载、使用、修改和分发，分发副本时请保留版权与许可声明。[完整许可证](LICENSE)

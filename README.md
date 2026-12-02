# ReTime

<a href="assets/icon.svg"><img src="assets/icon.png" width="80" height="80" alt="ReTime 白底黑色水波与指针图标"></a>

ReTime 是一款桌面提醒清单，提供 macOS 和 Windows 版本。输入「明天 09:30 开会」，按回车就记好了。半透明小窗可以常驻桌面，也可以收进屏幕边缘。做完一件，勾掉它，下一件就会排到前面。

**作者**　[fantasea111](https://github.com/fantasea111)（产品设计、使用体验反馈与图标定稿）和 Codex（开发与测试）

**[下载 ReTime 1.2.3 预览版 · macOS DMG](https://github.com/fantasea111/ReTime/releases/download/v1.2.3/ReTime-1.2.3-macOS-universal.dmg)**　·　[备用 ZIP 下载](https://github.com/fantasea111/ReTime/releases/download/v1.2.3/ReTime-1.2.3-macOS-universal.zip)　·　[版本说明](https://github.com/fantasea111/ReTime/releases/tag/v1.2.3)

适用于 macOS 13 及以上版本。一个 Universal 2 安装包同时支持 Apple 芯片和 Intel Mac。

<img src="assets/screenshot.png" width="396" alt="ReTime 桌面小窗，左侧列出提醒时间，右侧是事项和完成按钮，底部可以直接输入下一件事">

## Windows 安装和使用

Windows 1.3.0 预览版适用于 Windows 10 22H2 和 Windows 11 的 64 位 x64 设备。双击 `ReTime-1.3.0-Windows-x64-Setup.exe`，按向导安装，再从开始菜单打开 ReTime。安装使用当前用户的账户。测试分支的 Windows Actions 任务通过后，可在任务页面的 Artifacts 下载包含安装程序的压缩包。[Windows 构建记录](https://github.com/fantasea111/ReTime/actions/workflows/windows.yml)

试着输入「明天 09:30 开会」并按回车。右上角的叠层按钮切换置底与置顶，旁边的收起按钮把清单收进屏幕边缘。在任务栏通知区域单击 ReTime 图标可以找回清单。需要到点提醒时，请让程序保持运行，收起成侧签也可以。电脑休眠或应用已退出时，待处理的过期事项会在唤醒或重新打开后提醒。

事项、草稿和偏好保存在 `%LOCALAPPDATA%\ReTime\data`。升级时从托盘菜单退出，再运行新安装包。Windows 的「已安装的应用」可以卸载 ReTime，卸载后仍会保留本机事项。Windows 开发者可使用 .NET SDK、.NET Framework 4.8 参考程序集及 NSIS 3，在 PowerShell 中执行 `./windows/build.ps1 -Test` 构建并检查安装包。

## macOS 安装和首次打开

1. 下载并双击 `ReTime-1.2.3-macOS-universal.dmg`。如果正在使用旧版，先按 `⌘Q` 退出旧应用。
2. 在打开的磁盘窗口中，把 `ReTime.app` 拖到同一窗口的「应用程序」（Applications）文件夹。升级同名应用时，按访达提示选择「替换」。
3. 复制完成后，在访达侧边栏推出 ReTime 磁盘，再从「应用程序」打开 ReTime。
4. 在小窗底部输入 `明天 09:30 开会`。输入框上方会显示识别出的日期和时间，确认后按回车。第一次添加定时事项时，macOS 可能询问是否允许通知。

若下载了 ZIP，解压后将 `ReTime.app` 拖入「应用程序」即可。两个安装包包含同一版本的应用。

**可选的下载校验**。将所选安装包与对应的校验文件放在同一目录，在该目录运行下表中的命令。看到文件名和 `OK` 即表示下载完整。

| 安装包 | 校验文件 | 命令 |
| --- | --- | --- |
| DMG | [下载 DMG 校验文件](https://github.com/fantasea111/ReTime/releases/download/v1.2.3/ReTime-1.2.3-macOS-universal.dmg.sha256) | `shasum -a 256 -c ReTime-1.2.3-macOS-universal.dmg.sha256` |
| ZIP | [下载 ZIP 校验文件](https://github.com/fantasea111/ReTime/releases/download/v1.2.3/SHA256SUMS.txt) | `shasum -a 256 -c SHA256SUMS.txt` |

**如果 macOS 提示无法验证开发者**，这是因为 1.2.3 预览版中的应用采用临时签名，尚未经过 Apple 公证。确认来自本仓库且校验通过后，可以先尝试打开，再到「系统设置 → 隐私与安全性」找到 ReTime，选择「仍要打开」并确认。系统通常会记住这份应用的例外。若系统明确提示检测到恶意软件，请停止打开。[Apple 关于安全打开 Mac 应用的说明](https://support.apple.com/zh-cn/102445)

## 怎样记一条事项

把时间写在最前面，后面接要做的事。日期和时刻以 Mac 的本地时间为准。

| 输入 | 保存结果 |
| --- | --- |
| `明天 09:30 开会` | 明天上午 9:30 提醒「开会」。 |
| `下午三点半整理纪要` | 识别为 15:30。只写时刻时，如果今天这一分钟已经过去，就排到明天。 |
| `下周一上午九点复盘` | 下周一 09:00 提醒「复盘」。 |
| `12月3日 14:00 交初稿` | 最近一个 12 月 3 日的 14:00 提醒「交初稿」。也可以在开头写明年份。 |
| `整理客户反馈` | 保存为「未定时」，留在待办清单里。 |

输入框上方的预览就是将要保存的时间。想从日历选择，可以点输入框左侧的日历图标，填写名称、日期与时刻。只写事项时，预览会显示「仅记录，不设提醒」。未提交的文字会保留为草稿。

## 看清单和处理提醒

待办按提醒时间从早到晚排列，已经到点的排在前面，未定时事项排在后面。「已完成」按完成时间倒序排列。每天结束时也可以在这里回看当天做了什么。

| 想做什么 | 在哪里操作 |
| --- | --- |
| 完成或恢复 | 点事项右侧的圆圈。在「已完成」里再点一次，事项就回到待办。 |
| 改期或取消定时 | 点事项的时间或名称进入编辑。调整日期和时间，或关掉「设置提醒时间」，然后保存。 |
| 到点但还在忙 | 在到点事项下方选「稍后 10 分钟」，提醒会改到从现在起十分钟后。选「知道了」只收起这次提醒，事项仍在待办中。 |
| 删除或撤销误操作 | 点行末的「…」或右击事项，选择「删除事项」。刚操作完时，清单底部会短暂显示「撤销」。 |

**收到了系统通知**，可以点通知回到对应事项。**到点却没看到横幅**，先在小窗的「桌面设置 → 通知设置」查看授权，以及 macOS 的横幅、声音和专注模式设置。应用运行时，清单内也会显示到点状态。获准通知后，ReTime 会向 macOS 预排最近的 60 条未来定时事项，运行时再补充后续安排。

## 让小窗适合自己的桌面

- **窗口置顶或置底（1.3.0 起）**。点击右上角收起按钮左边的叠层图标，清单会沉到其他应用窗口下方。再点一次，清单就会持续置顶。重启后会记住你的选择。如果清单被完全盖住，可以从菜单栏的 ReTime 图标选择「将清单置顶」。想让它像普通窗口一样随点击前后切换，可以在「桌面设置 → 窗口层级」选「普通」。
- **移动和透明度**。拖动顶栏空白处可以移动窗口。在「桌面设置」中可以把背景不透明度调至 50%–100%。
- **少占一点空间**。点顶栏的收缩箭头切换紧凑模式。点侧栏按钮，或双击顶栏空白处，可以把窗口收成侧签。「收起位置」可选左侧或右侧。
- **找回清单**。点屏幕边缘的侧签或程序坞图标可展开窗口。菜单栏也提供显示清单和「快速记一件」的入口。
- **用键盘补记**。ReTime 在前台时，按 `⌘N` 聚焦输入框，按回车保存。`⌘H` 隐藏应用，`⌘M` 最小化小窗，`⌘Q` 退出。

## 旧版升级和本地数据

ReTime 原名「时溯」，早期版本名为「栖时」。升级前先退出旧应用，再打开 `ReTime.app`。新版沿用原应用标识、数据目录及已登记提醒的标识，已有事项、完成记录、草稿和窗口偏好都能接续使用。此前的安装包仍可从历史发布页获取。[1.2.2 预览版](https://github.com/fantasea111/ReTime/releases/tag/v1.2.2)

事项和完成记录保存在 `~/Library/Application Support/Qishi/reminders.json`。如需备份清单，退出应用后在访达中按 `⇧⌘G`，输入 `~/Library/Application Support/Qishi/`，复制 `reminders.json` 即可。窗口位置、桌面设置和草稿保存在当前 macOS 用户的应用偏好中，备份清单文件仅包含事项及完成记录。

应用无需账号，提醒由 macOS 在本机调度。项目没有云端同步和分析 SDK。

## 从源码构建

在装有 Xcode 或 Xcode Command Line Tools 的 Mac 上执行以下命令。项目使用 Swift、AppKit、SwiftUI 和 UserNotifications，构建脚本使用 Apple 工具链，无需安装第三方包。

```sh
git clone https://github.com/fantasea111/ReTime.git
cd ReTime
./pack/build.sh
open build/ReTime.app
```

运行 `./scripts/test.sh` 可构建应用并检查时间解析、排序、撤销、本地读写、桌面窗口和通知行为。运行 `./scripts/release.sh` 可在 `dist/` 中生成拖放安装用的 DMG、备用 ZIP 和各自的 SHA-256 校验文件。

| 目录 | 内容 |
| --- | --- |
| `src/` | 输入解析、事项存储、清单界面、桌面窗口和通知调度。 |
| `tests/` | 事项、时间和桌面行为检查，以及独立窗口测试。 |
| `pack/` | 应用元数据、原生图标生成器和 Universal 2 构建脚本。 |
| `scripts/`、`.github/workflows/` | 本地验证、打包以及 GitHub 自动检查和发布草稿流程。 |

维护者可按发布指南完成版本号核对、应用签名、Apple 公证及 GitHub Release 发布。[发布指南](docs/RELEASING.md)

## 开源许可

ReTime 采用 MIT 许可证。欢迎使用、修改和再分发，分发副本时请保留原版权和许可声明。[完整许可证](LICENSE)

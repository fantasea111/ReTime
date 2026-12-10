# ReTime

简体中文 · [English](README.en.md) · [下载 Windows 或 Mac 版](#下载-retime-153-预览版)

<a href="assets/icon.svg"><img src="assets/icon.png" width="80" height="80" alt="ReTime 图标"></a>

**下午 4:41，你随手写下 `5点开会`，ReTime 就把「开会」排在今天 17:00。** 如果你习惯先在便签上写一句话，再打开日历填标题、日期和时间，ReTime 可以省下第二遍录入。在 Windows 或 Mac 桌面的小窗里，看一眼时间预览，按回车就记好了。

## 同一场会，你会怎么记？

| 随手写下 | 事项 | 时间预览 |
| --- | --- | --- |
| `明天下午三点和同事过方案` | 和同事过方案 | 明天 15:00 |
| `和同事明天下午三点过方案` | 和同事过方案 | 明天 15:00 |
| `和同事过方案，明天下午三点` | 和同事过方案 | 明天 15:00 |
| `Team sync 明天 15:00` | Team sync | 明天 15:00 |

你可以先写事情，也可以把时间放在句首、句中或句尾。**事项名沿用你自己的用词，时间可以用中文或英文表达**，两种界面都能识别。哪怕团队习惯用西班牙语给会议起名，写下 `明天 15:00 reunión de diseño`，清单也会保留原来的会议名。

## 记下之后，怎么提醒也由你定

- **开会要准时，写纪要可以安静。** 给三点的会选「提醒」，给四点整理纪要选「安静」。两件事都会按时间排进清单，只有开会那条会在到点时提醒你。下次记事会沿用你上次选的模式。
- **做完一件，抬眼看下一件。** 半透明清单可以常驻桌面。勾掉刚做完的事，下一件就排到前面。需要专心时，把小窗收进屏幕边缘，想看时再展开。
- **随手写的内容留在自己电脑上。** 时间识别、事项和草稿都在本机处理和保存，打开就能开始记。

<img src="assets/windows-board.png" width="340" alt="Windows 桌面清单，左侧是时间，右侧是事项和完成按钮">

## 下载 ReTime 1.5.3 预览版

Windows 版修复了编辑事项时「设置时间」一行偶尔出现重叠文字和黑条的问题。

| 我的电脑 | 安装包 |
| --- | --- |
| Windows 10 22H2 或 Windows 11，x64 | **[下载 Windows 安装程序（EXE）](https://github.com/fantasea111/ReTime/releases/download/v1.5.3/ReTime-1.5.3-Windows-x64-Setup.exe)** |
| macOS 13 或更高版本，Apple 芯片或 Intel | **[下载 macOS 磁盘映像（DMG）](https://github.com/fantasea111/ReTime/releases/download/v1.5.3/ReTime-1.5.3-macOS-universal.dmg)** · [备用 ZIP](https://github.com/fantasea111/ReTime/releases/download/v1.5.3/ReTime-1.5.3-macOS-universal.zip) |

[查看 1.5.3 版本说明](https://github.com/fantasea111/ReTime/releases/tag/v1.5.3)

## 几种常用的记法

ReTime 按电脑当前的本地日期和时区预填时间。回车前可以看预览，也可以点输入框左侧的日历手动选择。

| 输入 | 结果 |
| --- | --- |
| `5点开会` | 16:41 输入时，选今天 17:00。写成 `早上5点开会` 或 `05:00 开会`，则选明天 05:00。 |
| `半小时后提醒我喝水` | 保存「喝水」，时间是从保存时刻起半小时后。 |
| `Meeting tomorrow at 3 pm` | 保存「Meeting」，时间是明天 15:00。 |
| `下周一上午九点复盘` | 保存「复盘」，时间是下周一 09:00。 |
| `整理客户反馈` | 保存为未定时事项。只写 `明天开会` 也会保留原文，等你补上具体时刻。 |
| `九点或十点开会` | 提示有两个可能的时间。可以改成其中一个，或点日历自己选。 |

未提交的文字会保留为草稿。已保存的事项也可以改时间，或单独切换「提醒」和「安静」。

### 1.5.4 测试版可以这样试

- 写下 `两天后上午九点整理纪要`，核对预览日期，再按回车。清单里应显示完整的「整理纪要」。英文也可以写 `Call Sam in an hour and a half`，预览时间是 90 分钟后。
- 在新增事项窗口输入 `明天 9:`，先看输入框旁的提示。补全时间，或用日期和时间控件指定时刻，再保存。
- 在 Windows 主窗的到点提醒上点「完成」，就能接着看下一件。Mac 上多条提醒同时到点时，退出并重新打开，尚未处理的提醒仍会出现。

## 切换界面语言

点小窗右上角的 **桌面设置**，在 **语言 / Language** 中选择 **English** 或 **简体中文**。Mac 会立即记住选择。Windows 会先显示所选语言，点 **保存 / Save** 后记住选择，点 **取消 / Cancel** 可切回。已有事项的标题、时间和正在输入的草稿都会保留。

## Windows 安装

从 1.5.2 起，Windows 清单和桌面设置都使用圆角窗口。清单中的时间和事项、设置里的选项都用了更大的字号。

<img src="assets/windows-settings.png" width="280" alt="Windows 英文桌面设置，展示界面语言、窗口层级、收起位置和透明度">

1. 下载上方的 EXE。如果电脑上已装 ReTime，先右击任务栏通知区域的 ReTime 图标，选择「退出 ReTime」，然后从原来的 Windows 用户账户运行新版安装包。
2. 双击 `ReTime-1.5.3-Windows-x64-Setup.exe`，按向导安装到当前用户账户。安装程序需要 .NET Framework 4.8 或更高版本，缺少时会提示。
3. 安装完成后，从开始菜单打开 ReTime。输入「明天 09:30 开会」并按回车，即可记下第一条提醒。

此预览版的 EXE 尚未使用发布者证书签名，首次打开时 Windows SmartScreen 可能会显示「未知发布者」。下载来源和文件校验方法见下方。覆盖安装会保留已有事项、草稿和桌面设置。需要卸载时，在 Windows 设置的应用列表中选择 ReTime，卸载后仍会保留本机事项。

## macOS 安装

1. 下载并双击 `ReTime-1.5.3-macOS-universal.dmg`。如果正在使用旧版，先按 `⌘Q` 退出旧应用。
2. 在打开的磁盘窗口中，把 `ReTime.app` 拖到同一窗口的「应用程序」（Applications）文件夹。升级同名应用时，按访达提示选择「替换」。
3. 复制完成后，在访达侧边栏推出 ReTime 磁盘，再从「应用程序」打开 ReTime。
4. 在小窗底部输入 `明天 09:30 开会`，确认输入框上方显示的提醒时间后按回车。第一次为定时事项选择提醒时，macOS 可能询问是否允许通知。

若下载了 ZIP，解压后将 `ReTime.app` 拖入「应用程序」即可。DMG 和 ZIP 包含同一份 Universal 2 应用。

<img src="assets/screenshot.png" width="396" alt="ReTime 桌面小窗，左侧列出提醒时间，右侧是事项和完成按钮，底部可以直接输入下一件事">

**如果 macOS 提示无法验证开发者**，这是因为本预览版采用临时签名，尚未经过 Apple 公证。确认来自本仓库且校验通过后，可以先尝试打开，再到「系统设置 → 隐私与安全性」找到 ReTime，选择「仍要打开」并确认。系统通常会记住这份应用的例外。若系统明确提示检测到恶意软件，请停止打开。[Apple 关于安全打开 Mac 应用的说明](https://support.apple.com/zh-cn/102445)

### 校验下载文件（可选）

将所选安装包与对应的校验文件放在同一目录，在该目录打开 PowerShell 或终端。

| 安装包 | SHA-256 校验文件 | 验证方式 |
| --- | --- | --- |
| Windows EXE | [下载 EXE 校验文件](https://github.com/fantasea111/ReTime/releases/download/v1.5.3/ReTime-1.5.3-Windows-x64-Setup.exe.sha256) | 在 PowerShell 运行 `Get-FileHash .\ReTime-1.5.3-Windows-x64-Setup.exe -Algorithm SHA256`，将输出的 `Hash` 与校验文件第一段逐位比对，字母大小写均可。 |
| macOS DMG | [下载 DMG 校验文件](https://github.com/fantasea111/ReTime/releases/download/v1.5.3/ReTime-1.5.3-macOS-universal.dmg.sha256) | 在终端运行 `shasum -a 256 -c ReTime-1.5.3-macOS-universal.dmg.sha256`，应显示文件名和 `OK`。 |
| macOS ZIP | [下载 ZIP 校验文件](https://github.com/fantasea111/ReTime/releases/download/v1.5.3/SHA256SUMS.txt) | 在终端运行 `shasum -a 256 -c SHA256SUMS.txt`，应显示文件名和 `OK`。 |

## 看清单和处理提醒

待办按提醒时间从早到晚排列，已经到点的排在前面，未定时事项排在后面。「已完成」按完成时间倒序排列。每天结束时也可以在这里回看当天做了什么。

| 想做什么 | 在哪里操作 |
| --- | --- |
| 完成或恢复 | 点事项右侧的圆圈。在「已完成」里再点一次，事项就回到待办。 |
| 改期或取消定时 | 点事项的时间或名称进入编辑。调整日期和时间，或关闭时间选项，然后保存。 |
| 到点但还在忙 | 在到点提醒中选「稍后 10 分钟」，提醒会改到从现在起十分钟后。选「知道了」只收起这次提醒，事项仍在待办中。 |
| 删除或撤销误操作 | 点行末的「…」或右击事项，选择「删除事项」。需要恢复时点击清单底部的「撤销」。 |

**Windows** 请让 ReTime 保持运行，收成侧签也能提醒。小窗被遮住、收起或最小化时，到点事项会弹出提醒卡片。电脑休眠或应用退出期间错过的事项，会在唤醒或重新打开后提醒。

**macOS** 可以点系统通知回到对应事项。如果没有看到横幅，在「桌面设置 → 通知设置」查看授权，并检查 macOS 的横幅、声音和专注模式设置。获准通知后，ReTime 会向系统预排最近的 60 条已开启提醒的未来事项，运行时再补充后续安排。

## 让小窗适合自己的桌面

- **窗口置顶或置底（1.3.0 起）**。点击右上角收起按钮左边的叠层图标，清单会沉到其他应用窗口下方。再点一次，清单就会持续置顶。重启后会记住你的选择。如果清单被完全盖住，可以从 Mac 菜单栏或 Windows 任务栏通知区域的 ReTime 菜单选择「将清单置顶」。想让它像普通窗口一样随点击前后切换，可以在「桌面设置」的窗口层级中选择普通窗口。
- **移动和透明度**。拖动顶栏空白处可以移动窗口。在「桌面设置」中可以把不透明度调至 50%–100%。
- **少占一点空间**。点顶栏的收缩箭头切换紧凑模式。点侧栏按钮，或双击顶栏空白处，可以把窗口收成侧签。「收起位置」可选左侧或右侧。
- **找回清单**。点屏幕边缘的侧签即可展开。Mac 上也可点程序坞图标，Windows 上可单击任务栏通知区域的 ReTime 图标。两个平台的 ReTime 菜单中都有「快速记一件」。
- **用键盘补记**。ReTime 在前台时，用 `⌘N`（macOS）或 `Ctrl+N`（Windows）聚焦输入框，按回车保存。在 Mac 上，`⌘H` 隐藏应用，`⌘M` 最小化小窗，`⌘Q` 退出。

## 旧版升级和本地数据

**macOS** 的 ReTime 原名「时溯」，早期版本名为「栖时」。升级前先退出旧应用，再打开 `ReTime.app`。新版沿用原应用标识、数据目录及已登记提醒的标识，已有事项、完成记录、草稿和窗口偏好都能接续使用。此前的安装包仍可从历史发布页获取。[1.5.2 预览版](https://github.com/fantasea111/ReTime/releases/tag/v1.5.2) · [1.5.0 预览版](https://github.com/fantasea111/ReTime/releases/tag/v1.5.0) · [1.4.0 预览版](https://github.com/fantasea111/ReTime/releases/tag/v1.4.0) · [1.3.0 预览版](https://github.com/fantasea111/ReTime/releases/tag/v1.3.0) · [1.2.2 预览版](https://github.com/fantasea111/ReTime/releases/tag/v1.2.2)

事项和完成记录保存在 `~/Library/Application Support/Qishi/reminders.json`。如需备份清单，退出应用后在访达中按 `⇧⌘G`，输入 `~/Library/Application Support/Qishi/`，复制 `reminders.json` 即可。窗口位置、桌面设置和草稿保存在当前 macOS 用户的应用偏好中，备份清单文件仅包含事项及完成记录。

**Windows** 的事项和完成记录保存在 `%LOCALAPPDATA%\ReTime\data\reminders.json`，草稿和桌面偏好保存在同目录的 `settings.json`。备份时先退出程序，在文件资源管理器的地址栏输入 `%LOCALAPPDATA%\ReTime\data`，复制整个文件夹。

两个版本都在本机保存数据，无需账号。项目没有云端同步和分析 SDK。

## 从源码构建

在装有 Xcode 或 Xcode Command Line Tools 的 Mac 上执行以下命令。macOS 版使用 Swift、AppKit、SwiftUI 和 UserNotifications，构建脚本使用 Apple 工具链，无需安装第三方包。

```sh
git clone https://github.com/fantasea111/ReTime.git
cd ReTime
./pack/build.sh
open build/ReTime.app
```

运行 `./scripts/test.sh` 可构建应用并检查时间解析、排序、撤销、本地读写、桌面窗口和通知行为。运行 `./scripts/release.sh` 可在 `dist/` 中生成拖放安装用的 DMG、备用 ZIP 和各自的 SHA-256 校验文件。

在 Windows 上准备 .NET SDK、.NET Framework 4.8 参考程序集及 NSIS 3，克隆仓库后在项目根目录的 PowerShell 中运行以下命令。脚本会执行模型和桌面测试，并在 `windows/dist/` 生成 EXE 和 SHA-256 校验文件。

```powershell
.\windows\build.ps1 -Test
```

| 目录 | 内容 |
| --- | --- |
| `src/` | 输入解析、事项存储、清单界面、桌面窗口和通知调度。 |
| `tests/` | 事项、时间和桌面行为检查，以及独立窗口测试。 |
| `pack/` | 应用元数据、原生图标生成器和 Universal 2 构建脚本。 |
| `windows/` | Windows 桌面程序、测试、图标与 NSIS 安装脚本。 |
| `scripts/`、`.github/workflows/` | 本地验证、打包以及 GitHub 自动检查和发布草稿流程。 |

维护者可按发布指南完成版本号核对、应用签名、Apple 公证及 GitHub Release 发布。[发布指南](docs/RELEASING.md)

## 作者与开源许可

**作者**　[fantasea111](https://github.com/fantasea111)（产品设计、使用体验反馈与图标定稿）和 Codex（开发与测试）

ReTime 采用 MIT 许可证。欢迎使用、修改和再分发，分发副本时请保留原版权和许可声明。[完整许可证](LICENSE)

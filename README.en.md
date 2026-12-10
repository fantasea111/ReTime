# ReTime

[简体中文](README.md) · English · [Download for Windows or Mac](#download-retime-153-preview)

**ReTime is a desktop reminder list for Windows and macOS that lets you write a plan in your own words.** Type `Meeting tomorrow at 3 pm`. ReTime picks out the task (**Meeting**) and the time (**tomorrow, 3:00 PM**). Check the preview, choose **Remind** or **Quiet**, and press Enter.

## One meeting, three ways to write it

| What you type | What lands on your list |
| --- | --- |
| `Meeting tomorrow at 3 pm` | Meeting · tomorrow at 3:00 PM |
| `开会，明天下午三点` | 开会 · tomorrow at 3:00 PM |
| `明天 15:00 meeting` | meeting · tomorrow at 3:00 PM |

Write the task first, lead with the time, or use an English task name with a Chinese time expression. ReTime recognizes English and Chinese times in either interface and keeps the task title in the language you wrote it. If you usually jot a note and then copy it into a calendar, that same line in ReTime fills in the title, date, and time. You can also pick the time yourself. Titles can use other languages too. For example, `明天 15:00 reunión de diseño` keeps the Spanish meeting name and schedules it for tomorrow at 3:00 PM.

- **Choose which plans interrupt you.** Choose **Remind** for a meeting you need to join on time. Choose **Quiet** for a draft you want to work on at three. Both appear in time order. Only the meeting interrupts you. ReTime remembers your last choice for the next entry.
- **Check what’s next when you finish something.** Tick off a task and glance at the next one in the translucent desktop list. Keep it on top while you work through your tasks, or tuck it into the screen edge while you focus.
- **Your plans stay on your computer.** Time recognition, tasks, and preferences are local. You can start writing as soon as you open the app, without creating an account.

<img src="assets/windows-board.png" width="340" alt="Windows list in Chinese showing two scheduled tasks and one untimed task"> <img src="assets/windows-settings.png" width="280" alt="Windows Desktop Settings in English with language, window level, screen edge and opacity controls">

## Download ReTime 1.5.3 preview

On Windows, this update fixes overlapping text and black streaks that could appear around **Set a time** when editing a task.

| Your computer | Download |
| --- | --- |
| Windows 10 22H2 or Windows 11, x64 | [Windows installer (EXE)](https://github.com/fantasea111/ReTime/releases/download/v1.5.3/ReTime-1.5.3-Windows-x64-Setup.exe) |
| macOS 13 or later, Apple silicon or Intel | [Mac disk image (DMG)](https://github.com/fantasea111/ReTime/releases/download/v1.5.3/ReTime-1.5.3-macOS-universal.dmg) · [Alternative ZIP](https://github.com/fantasea111/ReTime/releases/download/v1.5.3/ReTime-1.5.3-macOS-universal.zip) |

The release page includes SHA-256 checksums for all three downloads. [1.5.3 release notes and checksums](https://github.com/fantasea111/ReTime/releases/tag/v1.5.3)

- **macOS** — quit ReTime, open the DMG and drag ReTime into Applications. Choose **Replace** when Finder asks, then reopen ReTime from Applications.
- **Windows** — quit ReTime from the system tray, run the EXE from the same Windows account, then launch ReTime from the Start menu.

Upgrading in place keeps your existing tasks, draft and desktop settings.

The preview Mac app uses an ad hoc signature and has not been notarized. The Windows preview installer is unsigned.

## Try a few everyday plans

| Your note | Time preview |
| --- | --- |
| `Meet at 5` entered at 4:41 PM | Today at 5:00 PM, the next five o’clock |
| `Meet at 5 AM` entered at 4:41 PM | Tomorrow at 5:00 AM |
| `Remind me to stretch in 30 minutes` | 30 minutes after you save |
| `Call Sam on Friday at noon` | Friday at 12:00 PM |
| `Review the draft` | An untimed task |

ReTime uses your computer’s local date and time zone. Click a saved task to change its time or reminder mode. Keep ReTime running on Windows to receive alerts. On macOS, allow notifications for system alerts.

### Try the 1.5.4 test build

- Type `Call Sam in an hour and a half`. The preview should be 90 minutes from now, with **Call Sam** as the task. Try `两天后上午九点整理纪要` for 9 AM two days from now. The saved title keeps all four characters of **整理纪要**.
- In the new-task editor, type `明天 9:`. Complete the time or choose one in the date and time controls before saving.
- On Windows, click **Done** directly on the reminder at the top of the list. On Mac, if several tasks fall due together, alerts you have yet to handle are available when you reopen the app.

## Switch the interface language

Open **Desktop Settings → 语言 / Language** in the top-right toolbar. Choose **English** or **简体中文**. On Mac the choice is saved immediately. On Windows, click **Save** to keep the previewed language or **Cancel** to restore the previous one. Your draft, task titles, and scheduled times carry over.

## Build from source

On macOS, install Xcode or its Command Line Tools. From the root of this source tree, run:

```sh
./pack/build.sh
open build/ReTime.app
```

On Windows, install the .NET SDK, .NET Framework 4.8 reference assemblies, and NSIS 3. Run the following from the repository root in PowerShell to build and test the app and create the installer in `windows/dist/`.

```powershell
.\windows\build.ps1 -Test
```

Product design and user experience by fantasea111. Development and testing by Codex. [MIT license](LICENSE)

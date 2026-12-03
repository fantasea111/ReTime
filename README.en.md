# ReTime

[简体中文](README.md) · English

Type **“Meeting tomorrow at 3 pm”** and ReTime picks tomorrow at 3:00 PM in your computer’s local time. Press Enter to save. Each note can alert you when it is due or stay quiet on your list. ReTime remembers your choice for the next note.

ReTime is a translucent desktop list for Windows and macOS. Keep it above other windows, pin it underneath them, or collapse it to the edge of the screen. Notes and preferences are stored on your computer.

## Switch languages

The **1.5.2 preview** supports English and Simplified Chinese. Open **Desktop Settings** in the top-right toolbar and choose **English** or **简体中文** under **语言 / Language**. On Mac your choice takes effect and is saved immediately. On Windows the board previews your choice immediately. Click **Save** to keep it, or **Cancel** to return to the previous language. Your draft, saved titles, and scheduled times are preserved.

Both input languages work with either interface. Check the preview before pressing Enter, or use the calendar button to set the time yourself.

On both Windows and macOS, a spoken hour without a date or AM/PM uses its next occurrence. At 4:41 PM, `Meeting at 5` or `5点开会` picks 5:00 PM today. Entering `Meeting at 5 am` or `05:00 Meeting` picks 5:00 AM tomorrow.

| Try typing | What gets scheduled |
| --- | --- |
| `Meeting tomorrow at 3 pm` | Meeting, tomorrow at 3:00 PM |
| `Remind me to stretch in 30 minutes` | stretch, 30 minutes from when you save |
| `Call Sam on Friday at noon` | Call Sam, Friday at 12:00 PM |
| `开会，明天下午三点` | 开会, tomorrow at 3:00 PM |
| `Review the draft` | An untimed note |

In reminder mode, a timed note can alert you. In quiet mode, it keeps its place in the timeline and stays silent. Click a saved note to change its time or mode. Keep ReTime running on Windows to receive alerts. On macOS, allow notifications if you want system alerts.

## Download ReTime 1.5.2 preview

| Your computer | Download |
| --- | --- |
| Windows 10 22H2 or Windows 11, x64 | [Windows installer (EXE)](https://github.com/fantasea111/ReTime/releases/download/v1.5.2/ReTime-1.5.2-Windows-x64-Setup.exe) |
| macOS 13 or later, Apple silicon or Intel | [Mac disk image (DMG)](https://github.com/fantasea111/ReTime/releases/download/v1.5.2/ReTime-1.5.2-macOS-universal.dmg) · [Alternative ZIP](https://github.com/fantasea111/ReTime/releases/download/v1.5.2/ReTime-1.5.2-macOS-universal.zip) |

The release page includes SHA-256 checksums for all three downloads. [1.5.2 release notes and checksums](https://github.com/fantasea111/ReTime/releases/tag/v1.5.2)

- **macOS** — quit ReTime, open the DMG and drag ReTime into Applications. Choose **Replace** when Finder asks, then reopen ReTime from Applications.
- **Windows** — quit ReTime from the system tray, run the EXE from the same Windows account, then launch ReTime from the Start menu.

Upgrading in place keeps your existing tasks, draft and desktop settings.

The preview Mac app uses an ad hoc signature and has not been notarized. The Windows preview installer is unsigned.

## Windows list and settings

In 1.5.2 the list and Desktop Settings both have rounded corners. Larger type makes task titles, times and settings easier to read.

<img src="assets/windows-board.png" width="340" alt="Windows list in Chinese showing two scheduled tasks and one untimed task"> <img src="assets/windows-settings.png" width="280" alt="Windows Desktop Settings in English with language, window level, screen edge and opacity controls">

## Build the bilingual version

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

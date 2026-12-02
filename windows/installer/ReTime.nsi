# -*- coding: utf-8 -*-
Unicode true
RequestExecutionLevel user
ManifestDPIAware true
SetCompressor /SOLID lzma
!include "MUI2.nsh"
!include "LogicLib.nsh"
!include "WinVer.nsh"
!include "x64.nsh"

!ifndef VERSION
    !error "Pass -DVERSION, for example 1.3.0."
!endif
!ifndef APP_EXE
    !error "Pass -DAPP_EXE with the absolute path to ReTime.exe."
!endif
!ifndef SETUP_EXE
    !error "Pass -DSETUP_EXE with the absolute output file name."
!endif
!define REG_APP "Software\Microsoft\Windows\CurrentVersion\Uninstall\ReTime"
!define MUI_ICON "..\assets\ReTime.ico"
!define MUI_UNICON "..\assets\ReTime.ico"
Name "ReTime"
OutFile "${SETUP_EXE}"
InstallDir "$LOCALAPPDATA\Programs\ReTime"
VIProductVersion "${VERSION}.0"
VIAddVersionKey /LANG=2052 "ProductName" "ReTime"
VIAddVersionKey /LANG=2052 "FileDescription" "ReTime 安装程序"
VIAddVersionKey /LANG=2052 "ProductVersion" "${VERSION}"
VIAddVersionKey /LANG=2052 "FileVersion" "${VERSION}.0"
VIAddVersionKey /LANG=2052 "CompanyName" "fantasea111 和 Codex"
VIAddVersionKey /LANG=2052 "LegalCopyright" "MIT License · ReTime contributors"

!define MUI_ABORTWARNING
!define MUI_WELCOMEPAGE_TITLE "安装 ReTime ${VERSION}"
!define MUI_WELCOMEPAGE_TEXT "在桌面记下时间和事项，到点接收提醒。$\r$\n$\r$\nReTime 将安装到当前用户的开始菜单。升级会保留你的事项和桌面设置。"
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_INSTFILES
!define MUI_FINISHPAGE_RUN "$INSTDIR\ReTime.exe"
!define MUI_FINISHPAGE_RUN_TEXT "打开 ReTime"
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "SimpChinese"

Var AppMutex
Var Stage

Function .onInit
    ${IfNot} ${AtLeastWin10}
    ${OrIfNot} ${RunningX64}
        MessageBox MB_OK|MB_ICONSTOP "此版本适用于 64 位 Windows 10 或 Windows 11。" /SD IDOK
        SetErrorLevel 1633
        Abort
    ${EndIf}
    SetRegView 64
    ReadRegDWORD $0 HKLM "SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full" "Release"
    ${If} $0 < 528040
        MessageBox MB_OK|MB_ICONSTOP "请先安装 Microsoft .NET Framework 4.8 或更高版本，再重新运行安装程序。" /SD IDOK
        SetErrorLevel 1603
        Abort
    ${EndIf}
FunctionEnd

# Hold the app's session mutex during file replacement, including silent upgrades.
!macro LockApp UN
Function ${UN}LockApp
retry:
    System::Call 'kernel32::SetLastError(i 0)'
    System::Call 'kernel32::CreateMutexW(p 0, i 1, w "Local\ReTime.Windows.1") p.r0 ?e'
    Pop $1
    ${If} $0 == 0
        SetErrorLevel 1603
        Abort
    ${EndIf}
    ${If} $1 == 183
        System::Call 'kernel32::CloseHandle(p r0)'
        MessageBox MB_RETRYCANCEL|MB_ICONEXCLAMATION "ReTime 正在运行或更新。请从系统托盘退出 ReTime，或等其他安装窗口关闭，再点“重试”。" /SD IDCANCEL IDRETRY retry
        SetErrorLevel 1618
        Abort
    ${EndIf}
    StrCpy $AppMutex $0
FunctionEnd
!macroend
!insertmacro LockApp ""
!insertmacro LockApp "un."

!macro BackupFile NAME
    IfFileExists "$INSTDIR\${NAME}" 0 +3
    Rename "$INSTDIR\${NAME}" "$Stage\old\${NAME}"
    IfErrors restore
!macroend
!macro InstallFile NAME
    Rename "$Stage\${NAME}" "$INSTDIR\${NAME}"
    IfErrors undoInstall
!macroend
!macro UndoFile NAME
    IfFileExists "$Stage\${NAME}" +2 0
    Delete "$INSTDIR\${NAME}"
!macroend
!macro RestoreFile NAME
    IfFileExists "$Stage\old\${NAME}" 0 +2
    Rename "$Stage\old\${NAME}" "$INSTDIR\${NAME}"
!macroend

Section "安装"
    SetShellVarContext current
    StrCpy $INSTDIR "$LOCALAPPDATA\Programs\ReTime"
    Call LockApp
    # Stage in this directory so all renames are on the same volume.
    ClearErrors
    CreateDirectory "$INSTDIR"
    IfErrors failed
    GetTempFileName $Stage "$INSTDIR"
    IfErrors failed
    Delete "$Stage"
    IfErrors failed
    CreateDirectory "$Stage\old"
    IfErrors failed
    SetOutPath "$Stage"
    File /oname=ReTime.exe "${APP_EXE}"
    File /oname=ReTime.exe.config "${APP_EXE}.config"
    File /oname=LICENSE.txt "..\..\LICENSE"
    WriteUninstaller "$Stage\Uninstall.exe"
    IfErrors failed
    SetOutPath "$INSTDIR"

    !insertmacro BackupFile "ReTime.exe"
    !insertmacro BackupFile "ReTime.exe.config"
    !insertmacro BackupFile "LICENSE.txt"
    !insertmacro BackupFile "Uninstall.exe"
    !insertmacro InstallFile "ReTime.exe"
    !insertmacro InstallFile "ReTime.exe.config"
    !insertmacro InstallFile "LICENSE.txt"
    !insertmacro InstallFile "Uninstall.exe"

    # Write only this product's per-user entries. No HKLM or desktop shortcut.
    CreateShortcut "$SMPROGRAMS\ReTime.lnk" "$INSTDIR\ReTime.exe"
    WriteRegStr HKCU "${REG_APP}" "DisplayName" "ReTime"
    WriteRegStr HKCU "${REG_APP}" "DisplayVersion" "${VERSION}"
    WriteRegStr HKCU "${REG_APP}" "Publisher" "fantasea111 和 Codex"
    WriteRegStr HKCU "${REG_APP}" "DisplayIcon" "$INSTDIR\ReTime.exe,0"
    WriteRegStr HKCU "${REG_APP}" "InstallLocation" "$INSTDIR"
    WriteRegStr HKCU "${REG_APP}" "UninstallString" '$\"$INSTDIR\Uninstall.exe$\"'
    WriteRegStr HKCU "${REG_APP}" "QuietUninstallString" '$\"$INSTDIR\Uninstall.exe$\" /S'
    WriteRegDWORD HKCU "${REG_APP}" "NoModify" 1
    WriteRegDWORD HKCU "${REG_APP}" "NoRepair" 1
    IfErrors integrationFailed
    # Stage is a private directory created by this installation.
    RMDir /r "$Stage"
    System::Call 'kernel32::ReleaseMutex(p $AppMutex)'
    System::Call 'kernel32::CloseHandle(p $AppMutex)'
    Goto done

undoInstall:
    !insertmacro UndoFile "ReTime.exe"
    !insertmacro UndoFile "ReTime.exe.config"
    !insertmacro UndoFile "LICENSE.txt"
    !insertmacro UndoFile "Uninstall.exe"
restore:
    !insertmacro RestoreFile "ReTime.exe"
    !insertmacro RestoreFile "ReTime.exe.config"
    !insertmacro RestoreFile "LICENSE.txt"
    !insertmacro RestoreFile "Uninstall.exe"
failed:
    MessageBox MB_OK|MB_ICONSTOP "安装未完成。请检查磁盘空间及本机写入权限，然后重试。" /SD IDOK
    SetErrorLevel 1603
    Abort
integrationFailed:
    MessageBox MB_OK|MB_ICONSTOP "应用文件已复制，但开始菜单或卸载信息未写入。请重新运行安装程序完成修复。" /SD IDOK
    SetErrorLevel 1603
    Abort
done:
SectionEnd

Section "Uninstall"
    SetRegView 64
    SetShellVarContext current
    StrCpy $INSTDIR "$LOCALAPPDATA\Programs\ReTime"
    Call un.LockApp
    ClearErrors
    Delete "$INSTDIR\ReTime.exe"
    IfErrors uninstallFailed
    Delete "$INSTDIR\ReTime.exe.config"
    Delete "$INSTDIR\LICENSE.txt"
    Delete "$SMPROGRAMS\ReTime.lnk"
    DeleteRegKey HKCU "${REG_APP}"
    Delete "$INSTDIR\Uninstall.exe"
    RMDir "$INSTDIR"
    System::Call 'kernel32::ReleaseMutex(p $AppMutex)'
    System::Call 'kernel32::CloseHandle(p $AppMutex)'
    Goto done
uninstallFailed:
    MessageBox MB_OK|MB_ICONSTOP "无法移除 ReTime。请先退出正在运行的应用，再重新卸载。" /SD IDOK
    SetErrorLevel 1603
    Abort
done:
SectionEnd

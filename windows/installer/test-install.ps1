# Run on a clean Windows CI user profile. All fixture paths belong to that profile.
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Setup,
    [Parameter(Mandatory = $true)][string]$App
)
$ErrorActionPreference = 'Stop'
$Setup = (Resolve-Path -LiteralPath $Setup).Path
$App = (Resolve-Path -LiteralPath $App).Path
$installDir = Join-Path $env:LOCALAPPDATA 'Programs\ReTime'
$dataRoot = Join-Path $env:LOCALAPPDATA 'ReTime'
$dataDir = Join-Path $dataRoot 'data'
$marker = Join-Path $dataDir 'installer-smoke.txt'
$markerValue = [Guid]::NewGuid().ToString()
$uninstall = Join-Path $installDir 'Uninstall.exe'
$main = Join-Path $installDir 'ReTime.exe'
$shortcut = Join-Path ([Environment]::GetFolderPath('Programs')) 'ReTime.lnk'
$registration = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\ReTime'
foreach ($path in @($installDir, $registration, $shortcut, $dataRoot)) {
    if (Test-Path -LiteralPath $path) {
        throw "An existing ReTime profile or installation is present: $path"
    }
}
if (-not [Environment]::Is64BitProcess) { throw 'Run from a 64-bit PowerShell process.' }

function Invoke-Silent([string]$Program, [int]$ExpectedCode = 0) {
    $process = Start-Process -FilePath $Program -ArgumentList '/S' -PassThru -Wait
    if ($process.ExitCode -ne $ExpectedCode) {
        throw "$Program returned $($process.ExitCode); expected $ExpectedCode."
    }
}
function AssertInstalled {
    foreach ($pair in @(@($main, $App), @("$main.config", "$App.config"))) {
        if ((Get-FileHash -Algorithm SHA256 -LiteralPath $pair[0]).Hash -ne
            (Get-FileHash -Algorithm SHA256 -LiteralPath $pair[1]).Hash) {
            throw "Installed file differs from build output: $($pair[0])"
        }
    }
    $entry = Get-ItemProperty -LiteralPath $registration
    if ($entry.InstallLocation -ne $installDir -or $entry.DisplayName -ne 'ReTime' -or
        $entry.UninstallString -ne ('"' + $uninstall + '"')) { throw 'Incorrect uninstall registration.' }
    $shell = New-Object -ComObject WScript.Shell
    if (-not (Test-Path -LiteralPath $shortcut) -or $shell.CreateShortcut($shortcut).TargetPath -ne $main) {
        throw 'Start menu shortcut is missing or points to the wrong executable.'
    }
    if (-not (Test-Path -LiteralPath (Join-Path $installDir 'LICENSE.txt'))) { throw 'Missing license.' }
}
$first = $null
$second = $null
try {
    Invoke-Silent $Setup
    AssertInstalled
    New-Item -ItemType Directory -Force -Path $dataDir | Out-Null
    Set-Content -LiteralPath $marker -Value $markerValue -NoNewline

    $first = Start-Process -FilePath $main -PassThru
    $deadline = [DateTime]::UtcNow.AddSeconds(25)
    do {
        Start-Sleep -Milliseconds 200
        $first.Refresh()
        if ($first.HasExited) { throw "ReTime exited during startup with code $($first.ExitCode)." }
        # Match the application's board title rather than a generic startup error dialog.
        $board = $first.MainWindowHandle -ne [IntPtr]::Zero -and $first.MainWindowTitle.StartsWith("ReTime " + [char]0xb7)
    } until ($board -or [DateTime]::UtcNow -ge $deadline)
    if (-not $board) { throw 'The installed reminder board did not open.' }
    $second = Start-Process -FilePath $main -PassThru
    if (-not $second.WaitForExit(10000) -or $second.ExitCode -ne 0 -or $first.HasExited) {
        throw 'Second launch did not return to the running board.'
    }
    Invoke-Silent $Setup 1618
    if (-not $first.CloseMainWindow() -or -not $first.WaitForExit(10000) -or $first.ExitCode -ne 0) {
        throw 'The reminder board did not exit normally.'
    }
    AssertInstalled
    Invoke-Silent $Setup
    AssertInstalled
    Invoke-Silent $uninstall
    # NSIS moves a running uninstaller into the temporary directory before cleanup.
    $deadline = [DateTime]::UtcNow.AddSeconds(15)
    while ((Test-Path -LiteralPath $uninstall) -and [DateTime]::UtcNow -lt $deadline) {
        Start-Sleep -Milliseconds 100
    }
    foreach ($path in @($installDir, $registration, $shortcut)) {
        if (Test-Path -LiteralPath $path) { throw "Uninstall left an installation entry: $path" }
    }
    if ((Get-Content -LiteralPath $marker -Raw) -ne $markerValue) { throw 'User data was modified.' }
    Write-Output 'PASS per-user install, visible board, single instance, running-app protection, upgrade, shortcuts, uninstall, retained data'
} finally {
    foreach ($owned in @($second, $first)) {
        if ($null -ne $owned -and -not $owned.HasExited) {
            $owned.Kill()
            $null = $owned.WaitForExit(5000)
        }
    }
    if (Test-Path -LiteralPath $uninstall) { Invoke-Silent $uninstall }
    if ((Test-Path -LiteralPath $marker) -and (Get-Content -LiteralPath $marker -Raw) -eq $markerValue) {
        foreach ($name in @('settings.json', 'reminders.json', '.write-lock', 'installer-smoke.txt')) {
            $ownedFile = Join-Path $dataDir $name
            if (Test-Path -LiteralPath $ownedFile -PathType Leaf) { Remove-Item -LiteralPath $ownedFile }
        }
        foreach ($directory in @($dataDir, $dataRoot)) {
            if (@(Get-ChildItem -Force -LiteralPath $directory).Count -eq 0) {
                Remove-Item -LiteralPath $directory
            }
        }
    }
}

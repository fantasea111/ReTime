[CmdletBinding()]
param(
    [string]$OutputDirectory = (Join-Path $PSScriptRoot 'dist'),
    [switch]$Test
)
$ErrorActionPreference = 'Stop'
$OutputDirectory = [IO.Path]::GetFullPath($OutputDirectory)
$appOutput = Join-Path $OutputDirectory 'app'
$project = Join-Path $PSScriptRoot 'ReTime.csproj'
$version = ([xml](Get-Content -Raw $project)).Project.PropertyGroup.Version
$nsisCommand = Get-Command makensis.exe -ErrorAction SilentlyContinue
$nsis = if ($nsisCommand) { $nsisCommand.Source } else {
    Join-Path ([Environment]::GetFolderPath('ProgramFilesX86')) 'NSIS\makensis.exe'
}
if (-not (Test-Path -LiteralPath $nsis)) { throw 'Install NSIS 3 Unicode to build the installer.' }
function Invoke-BuildCheck([string]$Stage, [string]$Program, [string[]]$Arguments) {
    & $Program @Arguments 2>&1 | Tee-Object -Variable stageOutput | Out-Host
    $code = $LASTEXITCODE
    if ($code -eq 0) { return }
    if ($env:GITHUB_STEP_SUMMARY) {
        # Keep the failing tool's output readable in the public job summary.
        $tail = ($stageOutput | Select-Object -Last 15 | ForEach-Object { [string]$_ }) -join [Environment]::NewLine
        if ($tail.Length -gt 7000) { $tail = $tail.Substring($tail.Length - 7000) }
        $escaped = [Net.WebUtility]::HtmlEncode($tail)
        Add-Content -LiteralPath $env:GITHUB_STEP_SUMMARY -Value "### $Stage (exit $code)`n`n<pre>$escaped</pre>"
        $annotation = $tail.Replace('%', '%25').Replace("`r", '%0D').Replace("`n", '%0A')
        Write-Host "::error title=${Stage}::$annotation"
    }
    exit $code
}

Invoke-BuildCheck 'Build Windows application' 'dotnet' @('build', $project, '-c', 'Release', '-o', $appOutput, '--nologo')
if ($Test) {
    $checks = Join-Path $OutputDirectory 'checks'
    Invoke-BuildCheck 'Build Windows checks' 'dotnet' @('build', (Join-Path $PSScriptRoot 'tests\WindowsChecks.csproj'), '-c', 'Release', '-o', $checks, '--nologo')
    Invoke-BuildCheck 'Run Windows checks' (Join-Path $checks 'WindowsChecks.exe') @((Join-Path $OutputDirectory 'board.png'))
}
$setup = Join-Path $OutputDirectory "ReTime-$version-Windows-x64-Setup.exe"
$app = Join-Path $appOutput 'ReTime.exe'
& $nsis '/WX' '/INPUTCHARSET' 'UTF8' "/DVERSION=$version" "/DAPP_EXE=$app" "/DSETUP_EXE=$setup" (Join-Path $PSScriptRoot 'installer\ReTime.nsi')
if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $setup)) { throw 'Installer build failed.' }
$hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $setup).Hash.ToLowerInvariant()
[IO.File]::WriteAllText("$setup.sha256", "$hash  $([IO.Path]::GetFileName($setup))" + [char]10)
Write-Host "Installer: $setup"
Write-Host "SHA-256: $hash"

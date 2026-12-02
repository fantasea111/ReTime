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
& dotnet build $project -c Release -o $appOutput --nologo
if ($LASTEXITCODE -ne 0) { throw 'Application build failed.' }
if ($Test) {
    $checks = Join-Path $OutputDirectory 'checks'
    & dotnet build (Join-Path $PSScriptRoot 'tests\WindowsChecks.csproj') -c Release -o $checks --nologo
    if ($LASTEXITCODE -ne 0) { throw 'Could not build the Windows tests.' }
    & (Join-Path $checks 'WindowsChecks.exe') (Join-Path $OutputDirectory 'board.png')
    if ($LASTEXITCODE -ne 0) { throw 'Windows tests failed.' }
}
$setup = Join-Path $OutputDirectory "ReTime-$version-Windows-x64-Setup.exe"
$app = Join-Path $appOutput 'ReTime.exe'
& $nsis '/WX' '/INPUTCHARSET' 'UTF8' "/DVERSION=$version" "/DAPP_EXE=$app" "/DSETUP_EXE=$setup" (Join-Path $PSScriptRoot 'installer\ReTime.nsi')
if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $setup)) { throw 'Installer build failed.' }
$hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $setup).Hash.ToLowerInvariant()
[IO.File]::WriteAllText("$setup.sha256", "$hash  $([IO.Path]::GetFileName($setup))" + [char]10)
Write-Host "Installer: $setup"
Write-Host "SHA-256: $hash"

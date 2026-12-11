#Requires -RunAsAdministrator
param()
$ErrorActionPreference = 'Stop'
$machinePath = [Environment]::GetEnvironmentVariable('Path','Machine')
$previousPath = $env:Path
try {
    $env:Path = $machinePath
    foreach ($tool in 'git.exe','node.exe','npm.cmd','python.exe','pwsh.exe','cmake.exe','ninja.exe','ffmpeg.exe','ffprobe.exe') {
        $cmd = Get-Command $tool -CommandType Application -ErrorAction Stop | Select-Object -First 1
        if ($cmd.Source -match '\\(WindowsApps|WinGet\\Links|Users)\\') { throw "Service-unsafe tool path: $($cmd.Source)" }
        $versionArg = if ($tool -in 'ffmpeg.exe','ffprobe.exe') { '-version' } else { '--version' }
        & $cmd.Source $versionArg *> $null
        if ($LASTEXITCODE -ne 0) { throw "Tool failed: $tool" }
    }
    & 'C:\Program Files\Git\bin\bash.exe' --version *> $null
    if ($LASTEXITCODE -ne 0) { throw 'Git Bash failed.' }
    $programFilesX86 = [Environment]::GetEnvironmentVariable('ProgramFiles(x86)')
    $vswhere = Join-Path $programFilesX86 'Microsoft Visual Studio/Installer/vswhere.exe'
    $vs = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
    if ($LASTEXITCODE -ne 0 -or -not $vs) { throw 'MSVC Build Tools missing.' }
    if (-not (Test-Path "$programFilesX86/Windows Kits/10/Include/*/um/Windows.h")) { throw 'Windows SDK missing.' }
    $ci = Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\CI\Policy' -ErrorAction SilentlyContinue
    if ($ci -and $ci.PSObject.Properties.Name -contains 'VerifiedAndReputablePolicyState') {
        Write-Host "Smart App Control state: $($ci.VerifiedAndReputablePolicyState). Inspect CodeIntegrity logs if execution is blocked."
    }
    Write-Host 'Administrator preflight passed. Service-account build smoke test is still required.'
} finally { $env:Path = $previousPath }

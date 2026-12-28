#Requires -RunAsAdministrator
# Creates, removes or lists GitHub runners on this Windows machine. manage.ps1 calls it. ASCII only: Windows PowerShell 5.
# The registration or removal token comes from the RUNNER_TOKEN environment variable.
param(
    [Parameter(Mandatory)][ValidateSet('list', 'create', 'remove')][string]$Action,
    [ValidatePattern('^[A-Za-z0-9-]*$')][string]$Org,
    [ValidatePattern('^([a-z][a-z0-9]*(-[a-z0-9]+)+)?$')][string]$Name,
    [ValidatePattern('^[A-Za-z0-9_,-]*$')][string]$Labels,
    [ValidatePattern('^[0-9.]*$')][string]$Version,
    [ValidatePattern('^[a-f0-9]*$')][string]$Sha256,
    # A deploy runner needs Docker, which only LocalSystem can open; build runners stay on NETWORK SERVICE
    [switch]$Deploy
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$root = 'D:\actions-runner'

if ($Action -eq 'list') {
    foreach ($s in @(Get-CimInstance Win32_Service | Where-Object { $_.Name -like 'actions.runner.*' })) {
        $folder = Split-Path (Split-Path ($s.PathName -replace '^"([^"]+)".*$', '$1'))
        "$($s.Name -replace '^actions\.runner\.', '') | $($s.State) | $($s.StartName) | $folder"
    }
    return
}

if (-not $Org -or -not $Name) { throw 'Org and Name are required.' }
$token = $env:RUNNER_TOKEN
if (-not $token) { throw 'RUNNER_TOKEN is empty.' }
$dir = Join-Path $root $Name
$service = "actions.runner.$Org.$Name"

if ($Action -eq 'remove') {
    $file = Join-Path $dir '.runner'
    if (-not (Test-Path -LiteralPath $file)) { throw "$dir is not a registered runner." }
    $registration = Get-Content -LiteralPath $file -Raw | ConvertFrom-Json
    if ($registration.gitHubUrl.TrimEnd('/') -ne "https://github.com/$Org") { throw "$Name is registered with $($registration.gitHubUrl), not $Org." }
    Push-Location $dir
    try {
        # Also stops and deletes the service
        & .\config.cmd remove --token $token
        if ($LASTEXITCODE -ne 0) { throw 'Removal failed.' }
    } finally { Pop-Location }
    # Keep the folder: logs and work files stay until someone deletes them
    $kept = "$Name.removed-$(Get-Date -Format yyyyMMdd-HHmmss)"
    for ($i = 1; ; $i++) {
        # The stopped service can hold its files for a moment
        try { Rename-Item -LiteralPath $dir -NewName $kept; break } catch { if ($i -ge 10) { throw }; Start-Sleep -Seconds 2 }
    }
    "$Name removed, folder kept at $(Join-Path $root $kept)"
    return
}

if (-not $Labels -or $Version -notmatch '^\d+\.\d+\.\d+$' -or $Sha256.Length -ne 64) { throw 'Labels, Version and Sha256 are required.' }
if (Test-Path -LiteralPath $dir) { throw "$dir already exists, nothing was changed." }
# Services see the machine PATH only
$machinePath = [Environment]::GetEnvironmentVariable('Path', 'Machine') -split ';' | Where-Object { $_ }
$tools = if ($Deploy) { 'git.exe', 'docker.exe' } else { 'git.exe', 'node.exe', 'npm.cmd', 'python.exe', 'pwsh.exe', 'cmake.exe', 'ninja.exe', 'ffmpeg.exe' }
foreach ($tool in $tools) {
    if (-not ($machinePath | Where-Object { Test-Path -LiteralPath (Join-Path $_ $tool) -ErrorAction SilentlyContinue })) {
        "WARNING: $tool is not in the machine PATH, jobs may need it"
    }
}

$tmp = Join-Path ([IO.Path]::GetTempPath()) "github-runner-$([guid]::NewGuid())"
New-Item -ItemType Directory -Path $tmp | Out-Null
try {
    $zip = Join-Path $tmp 'runner.zip'
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest -UseBasicParsing -OutFile $zip -Uri "https://github.com/actions/runner/releases/download/v$Version/actions-runner-win-x64-$Version.zip"
    if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ne $Sha256) { throw 'Checksum mismatch.' }
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    Expand-Archive -LiteralPath $zip -DestinationPath $dir
    Push-Location $dir
    try {
        & .\config.cmd --url "https://github.com/$Org" --token $token --name $Name --runnergroup Default --labels $Labels --work _work --unattended --runasservice
        if ($LASTEXITCODE -ne 0) { throw 'Registration failed.' }
    } finally { Pop-Location }
} catch {
    # Nothing was registered: leave no half-installed folder behind
    if ((Test-Path -LiteralPath $dir) -and -not (Test-Path -LiteralPath (Join-Path $dir '.runner'))) { Remove-Item -LiteralPath $dir -Recurse -Force }
    throw
} finally {
    Remove-Item -LiteralPath $tmp -Recurse -Force
}

$account = 'NT AUTHORITY\NETWORK SERVICE'
if ($Deploy) {
    $account = 'LocalSystem'
    & sc.exe config $service obj= LocalSystem | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Could not change the service account.' }
    Restart-Service -Name $service
}
$s = Get-CimInstance Win32_Service | Where-Object { $_.Name -eq $service }
if (-not $s -or $s.State -ne 'Running' -or $s.StartMode -ne 'Auto' -or ($s.StartName -replace '\s', '') -ne ($account -replace '\s', '')) {
    throw "Unexpected service state: $($s.State), $($s.StartMode), $($s.StartName)."
}
"$Name is running as $account"

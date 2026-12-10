#Requires -RunAsAdministrator

param(
    [string]$RunnerVersion = "2.338.2",
    [string]$RunnerName = "arti-windows-01",
    [string]$RunnerDirectory,
    [Parameter(Mandatory=$true)][ValidatePattern("^[a-fA-F0-9]{64}$")][string]$ExpectedSha256,
    [string]$GitHubUrl = "https://github.com/arti-labs",
    [string]$RunnerGroup = "Default",
    [string]$RunnerLabels = "native,desktop,build,arti-labs"
)

$ErrorActionPreference = "Stop"
if (-not $RunnerDirectory) { $RunnerDirectory = Join-Path "D:\actions-runner" $RunnerName }
$RunnerDirectory = [IO.Path]::GetFullPath($RunnerDirectory)
$PreviousLocation = Get-Location
try {

New-Item -ItemType Directory `
    -Path $RunnerDirectory `
    -Force | Out-Null

Set-Location $RunnerDirectory

if (Test-Path ".runner") {
    Write-Host "Runner already registered." `
        -ForegroundColor Yellow
    $serviceFile = Join-Path $RunnerDirectory ".service"
    if (-not (Test-Path $serviceFile)) { throw "Registration exists but service metadata is missing. Inspect and repair or remove registration first." }
    $serviceName = (Get-Content $serviceFile -Raw).Trim()
    Get-Service -Name $serviceName -ErrorAction Stop
    return
}

$Archive = "actions-runner-win-x64-$RunnerVersion.zip"

$DownloadUrl = "https://github.com/actions/runner/releases/download/v$RunnerVersion/$Archive"

Write-Host "Downloading GitHub Actions Runner..." `
    -ForegroundColor Cyan

Invoke-WebRequest `
    -Uri $DownloadUrl `
    -OutFile $Archive

if ($ExpectedSha256) {
    if ((Get-FileHash $Archive -Algorithm SHA256).Hash -ne $ExpectedSha256) { Remove-Item $Archive; throw "Runner archive checksum mismatch." }
} else { Write-Warning "Runner checksum not supplied." }

Write-Host "Extracting runner..." `
    -ForegroundColor Cyan

Expand-Archive `
    -Path $Archive `
    -DestinationPath $RunnerDirectory `
    -Force

Remove-Item $Archive

$SecureToken = Read-Host `
    "Enter GitHub Runner Registration Token" `
    -AsSecureString

$Token = [System.Net.NetworkCredential]::new(
    "",
    $SecureToken
).Password

try {
    Write-Host "Registering runner..." `
        -ForegroundColor Cyan

    & .\config.cmd `
        --url $GitHubUrl `
        --token $Token `
        --name $RunnerName `
        --runnergroup $RunnerGroup `
        --labels $RunnerLabels `
        --work "_work" `
        --unattended `
        --runasservice `
        --windowslogonaccount "NT AUTHORITY\NETWORK SERVICE"

    if ($LASTEXITCODE -ne 0) {
        throw "Runner registration failed."
    }
}
finally {
    Remove-Variable Token -ErrorAction SilentlyContinue
    Remove-Variable SecureToken -ErrorAction SilentlyContinue
}

Write-Host "Windows Runner installed." `
    -ForegroundColor Green

if (-not (Test-Path ".service")) { throw "Service metadata missing after registration." }
Get-Service -Name (Get-Content ".service" -Raw).Trim()
} finally { Set-Location $PreviousLocation }


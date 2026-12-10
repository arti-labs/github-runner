#Requires -RunAsAdministrator

param(
    [string]$RunnerVersion = "2.338.2",
    [string]$RunnerName = "arti-windows-01",
    [string]$RunnerDirectory = "D:\actions-runner\arti-windows-01",
    [string]$GitHubUrl = "https://github.com/arti-labs",
    [string]$RunnerGroup = "Default",
    [string]$RunnerLabels = "desktop,build,arti-labs"
)

$ErrorActionPreference = "Stop"

New-Item -ItemType Directory `
    -Path $RunnerDirectory `
    -Force | Out-Null

Set-Location $RunnerDirectory

if (Test-Path ".runner") {
    Write-Host "Runner already registered." `
        -ForegroundColor Yellow
    return
}

$Archive = "actions-runner-win-x64-$RunnerVersion.zip"

$DownloadUrl = "https://github.com/actions/runner/releases/download/v$RunnerVersion/$Archive"

Write-Host "Downloading GitHub Actions Runner..." `
    -ForegroundColor Cyan

Invoke-WebRequest `
    -Uri $DownloadUrl `
    -OutFile $Archive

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
        --runasservice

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

Get-Service -Name "actions.runner.arti-labs.$RunnerName"

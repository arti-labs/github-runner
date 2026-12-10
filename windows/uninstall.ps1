#Requires -RunAsAdministrator

param(
    [string]$RunnerDirectory = "D:\actions-runner\arti-windows-01"
)

$ErrorActionPreference = "Stop"

Set-Location $RunnerDirectory

$SecureToken = Read-Host `
    "Enter GitHub Runner Removal Token" `
    -AsSecureString

$Token = [System.Net.NetworkCredential]::new(
    "",
    $SecureToken
).Password

try {
    & .\config.cmd remove --token $Token

    if ($LASTEXITCODE -ne 0) {
        throw "Runner removal failed."
    }
}
finally {
    Remove-Variable Token -ErrorAction SilentlyContinue
    Remove-Variable SecureToken -ErrorAction SilentlyContinue
}

Write-Host "Windows Runner removed." `
    -ForegroundColor Green

#Requires -RunAsAdministrator
$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
Push-Location $root
try {
    docker compose ps
    if ($LASTEXITCODE -ne 0) { throw "Docker Compose failed." }
    Get-Service 'actions.runner.arti-labs.arti-windows-*' -ErrorAction SilentlyContinue | Format-Table Name, Status, StartType -AutoSize
} finally { Pop-Location }

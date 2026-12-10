#Requires -RunAsAdministrator
$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
Push-Location $root
try {
    docker compose up -d --no-build
    if ($LASTEXITCODE -ne 0) { throw "Docker Compose failed." }
    Get-Service 'actions.runner.arti-labs.arti-windows-*' -ErrorAction SilentlyContinue | Start-Service
} finally { Pop-Location }

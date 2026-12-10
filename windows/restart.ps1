#Requires -RunAsAdministrator

param(
    [string]$RunnerName = "arti-windows-01",
    [string]$RunnerDirectory
)
$ErrorActionPreference = "Stop"
if (-not $RunnerDirectory) { $RunnerDirectory = Join-Path "D:\actions-runner" $RunnerName }
$metadata = Join-Path $RunnerDirectory ".service"
if (-not (Test-Path $metadata)) { throw "Runner service metadata not found: $metadata" }
$name = (Get-Content $metadata -Raw).Trim()
Restart-Service -Name $name
